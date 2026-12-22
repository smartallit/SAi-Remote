# SAiDesk-Remote / SM-Support installer helper for Windows.
# Installs the MSI silently, gives this machine its own random permanent password,
# and records ID + password in the SAiDesk-Remote Support console.
# Put next to: the .msi file and enroll.token (from the console). Run via install-windows.cmd.
param(
  [string]$Brand = "",                       # SAiDesk-Remote or SM-Support; detected from the .msi name if empty
  [string]$EnrollUrl = "https://support.smartallit.com/api/sai/enroll"
)
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

$msi = Get-ChildItem -Path $here -Filter *.msi | Select-Object -First 1
if (-not $msi) { throw "No .msi file found next to this script." }
if (-not $Brand) { $Brand = [IO.Path]::GetFileNameWithoutExtension($msi.Name) }
$exe = Join-Path $env:ProgramFiles "$Brand\$Brand.exe"

$token = $env:SAI_ENROLL_TOKEN
$tokenFile = Join-Path $here "enroll.token"
if (-not $token -and (Test-Path $tokenFile)) { $token = (Get-Content $tokenFile -Raw).Trim() }
if (-not $token) { Write-Warning "No enroll.token found: the password will be shown here but NOT sent to the console." }

Write-Host "Installing $($msi.Name) ..."
$p = Start-Process msiexec.exe -ArgumentList "/i `"$($msi.FullName)`" /qn /norestart" -Wait -PassThru
if ($p.ExitCode -ne 0 -and $p.ExitCode -ne 3010) { throw "msiexec failed with exit code $($p.ExitCode)" }

# Wait for the program and its service to come up
for ($i = 0; $i -lt 30 -and -not (Test-Path $exe); $i++) { Start-Sleep 1 }
if (-not (Test-Path $exe)) { throw "Installed program not found at $exe" }
Start-Sleep 10

# Random 12-character password (no look-alike characters)
$chars = "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789".ToCharArray()
$rng = [Security.Cryptography.RandomNumberGenerator]::Create()
$bytes = New-Object byte[] 12; $rng.GetBytes($bytes)
$password = -join ($bytes | ForEach-Object { $chars[$_ % $chars.Length] })

& $exe --password $password | Out-Null
Start-Sleep 2
$id = ""
for ($i = 0; $i -lt 15 -and -not $id; $i++) {
  $id = ((& $exe --get-id | Out-String).Trim() -replace '\s', '')
  if (-not $id) { Start-Sleep 2 }
}
if (-not $id) { throw "Could not read the machine ID from $exe" }

# Per-device secret: lets this machine report its one-time password to the console.
# Readable only by SYSTEM and Administrators.
$sb = New-Object byte[] 32; $rng.GetBytes($sb)
$deviceSecret = -join ($sb | ForEach-Object { $_.ToString("x2") })
$secretDir = Join-Path $env:ProgramData $Brand
New-Item -ItemType Directory -Force -Path $secretDir | Out-Null
$secretFile = Join-Path $secretDir "sai_device.secret"
Set-Content -Path $secretFile -Value $deviceSecret -NoNewline -Encoding ASCII
icacls $secretFile /inheritance:r /grant:r "*S-1-5-18:F" "*S-1-5-32-544:F" | Out-Null

$sent = $false
if ($token) {
  $body = @{ id = $id; password = $password; hostname = $env:COMPUTERNAME; os = "windows"; brand = $Brand; device_secret = $deviceSecret } | ConvertTo-Json -Compress
  try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $r = Invoke-RestMethod -Method Post -Uri $EnrollUrl -Body $body -ContentType "application/json" -Headers @{ "X-Enroll-Token" = $token } -TimeoutSec 20
    $sent = [bool]$r.ok
  } catch { Write-Warning "Could not reach the console: $($_.Exception.Message)" }
}

Write-Host ""
Write-Host "==========================================="
Write-Host " $Brand installed"
Write-Host " ID:       $id"
Write-Host " Password: $password"
if ($sent) { Write-Host " Saved to the SAiDesk-Remote Support console." }
else { Write-Host " NOT saved to the console: write the ID and password down now." }
Write-Host "==========================================="
