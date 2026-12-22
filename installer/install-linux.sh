#!/usr/bin/env bash
# SAiDesk-Remote / SM-Support installer helper for Ubuntu.
# Installs the .deb, gives this machine its own random permanent password,
# and records ID + password in the SAiDesk-Remote Support console.
# Put next to: the .deb file and enroll.token. Run: sudo bash install-linux.sh
set -euo pipefail
ENROLL_URL="${SAI_ENROLL_URL:-https://support.smartallit.com/api/sai/enroll}"
HERE="$(cd "$(dirname "$0")" && pwd)"
[ "$(id -u)" -eq 0 ] || { echo "Run with sudo: sudo bash $0"; exit 1; }

DEB="$(ls "$HERE"/*.deb 2>/dev/null | head -1 || true)"
[ -n "$DEB" ] || { echo "No .deb file found next to this script."; exit 1; }
APP="$(dpkg-deb -f "$DEB" Package)"                 # e.g. saidesk-remote
case "$APP" in saidesk-remote) BRAND="SAiDesk-Remote";; sm-support) BRAND="SM-Support";; *) BRAND="$APP";; esac

TOKEN="${SAI_ENROLL_TOKEN:-}"
[ -z "$TOKEN" ] && [ -f "$HERE/enroll.token" ] && TOKEN="$(tr -d ' \r\n' < "$HERE/enroll.token")"
[ -z "$TOKEN" ] && echo "WARNING: no enroll.token: the password will be shown here but NOT sent to the console."

echo "Installing $(basename "$DEB") ..."
apt-get install -y "$DEB"

BIN="$(command -v "$APP" || true)"
[ -z "$BIN" ] && [ -x "/usr/share/$APP/$APP" ] && BIN="/usr/share/$APP/$APP"
[ -n "$BIN" ] || { echo "Installed program $APP not found"; exit 1; }
systemctl enable --now "$APP" >/dev/null 2>&1 || true
sleep 10

PASSWORD="$(LC_ALL=C tr -dc 'ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnpqrstuvwxyz23456789' < /dev/urandom | head -c 12)"
"$BIN" --password "$PASSWORD" >/dev/null 2>&1 || true
sleep 2
ID=""
for i in $(seq 1 15); do ID="$("$BIN" --get-id 2>/dev/null | tr -d '[:space:]')"; [ -n "$ID" ] && break; sleep 2; done
[ -n "$ID" ] || { echo "Could not read the machine ID"; exit 1; }

# Per-device secret: lets this machine report its one-time password to the console.
# World-readable because the program's server runs as the desktop user on Linux;
# it only lets someone post reports for this one machine.
DEVICE_SECRET="$(head -c 32 /dev/urandom | od -An -tx1 | tr -d ' \n')"
mkdir -p "/etc/$APP"
umask 022; printf '%s' "$DEVICE_SECRET" > "/etc/$APP/sai_device.secret"; chmod 644 "/etc/$APP/sai_device.secret"

SENT=no
if [ -n "$TOKEN" ]; then
  BODY=$(printf '{"id":"%s","password":"%s","hostname":"%s","os":"linux","brand":"%s","device_secret":"%s"}' "$ID" "$PASSWORD" "$(hostname)" "$BRAND" "$DEVICE_SECRET")
  if curl -fsS --max-time 20 -X POST "$ENROLL_URL" -H "Content-Type: application/json" -H "X-Enroll-Token: $TOKEN" --data "$BODY" | grep -q '"ok":true'; then SENT=yes; fi
fi

echo
echo "==========================================="
echo " $BRAND installed"
echo " ID:       $ID"
echo " Password: $PASSWORD"
if [ "$SENT" = yes ]; then echo " Saved to the SAiDesk-Remote Support console."; else echo " NOT saved to the console: write the ID and password down now."; fi
echo "==========================================="
