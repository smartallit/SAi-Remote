// SAi: report this machine's one-time password to the SAiDesk-Remote Support console.
//
// Only runs on machines set up with the SAi install helper, which writes a per-device
// secret to:  Windows  %ProgramData%\<AppName>\sai_device.secret
//             Linux    /etc/<appname lowercase>/sai_device.secret
// Reports go over HTTPS only, authenticated by that per-device secret (no shared secret
// is compiled into the program). If the permanent password is later changed on this
// machine, it sends customer_changed once and stops sending passwords.
use hbb_common::{
    base64::{engine::general_purpose::STANDARD, Engine as _},
    config::Config,
    log,
    password_security::temporary_password,
    sha2::{Digest, Sha256},
};
use std::{path::PathBuf, time::Duration};

const REPORT_URL: &str = "SAI_REPORT_URL_PLACEHOLDER";
const CHECK_EVERY: Duration = Duration::from_secs(10);
const RESEND_EVERY: Duration = Duration::from_secs(30 * 60);

fn base_dir() -> PathBuf {
    let app = crate::get_app_name();
    #[cfg(windows)]
    {
        let pd = std::env::var("ProgramData").unwrap_or_else(|_| "C:\\ProgramData".into());
        return PathBuf::from(pd).join(app);
    }
    #[cfg(not(windows))]
    {
        PathBuf::from("/etc").join(app.to_lowercase())
    }
}

fn read_secret() -> Option<String> {
    let s = std::fs::read_to_string(base_dir().join("sai_device.secret")).ok()?;
    let s = s.trim().to_string();
    if s.len() == 64 && s.chars().all(|c| c.is_ascii_hexdigit()) {
        Some(s)
    } else {
        None
    }
}

fn fingerprint(v: &str) -> String {
    let mut h = Sha256::new();
    h.update(v.as_bytes());
    format!("{:x}", h.finalize())
}

fn permanent_fingerprint() -> String {
    let (storage, salt) = Config::get_local_permanent_password_storage_and_salt();
    fingerprint(&format!("{storage}|{salt}"))
}

fn post(secret: &str, body: String) -> bool {
    let client = match crate::hbbs_http::create_http_client_with_url_strict(REPORT_URL) {
        Ok(c) => c,
        Err(e) => {
            log::warn!("sai_report: client: {e}");
            return false;
        }
    };
    match client
        .post(REPORT_URL)
        .header("Content-Type", "application/json")
        .header("X-Device-Secret", secret)
        .body(body)
        .timeout(Duration::from_secs(20))
        .send()
    {
        Ok(r) if r.status().is_success() => true,
        Ok(r) => {
            log::warn!("sai_report: server answered {}", r.status());
            false
        }
        Err(e) => {
            log::warn!("sai_report: {e}");
            false
        }
    }
}

pub fn start() {
    std::thread::Builder::new()
        .name("sai-report".into())
        .spawn(run)
        .ok();
}

fn run() {
    // Baseline of the permanent password, per device secret, so a re-enroll resets it.
    let mut baseline: Option<(String, String)> = None; // (secret fingerprint, permanent fingerprint)
    let mut stopped_for: Option<String> = None; // secret fingerprint after customer_changed was sent
    let mut last_sent: Option<(String, std::time::Instant)> = None;
    loop {
        std::thread::sleep(CHECK_EVERY);
        let Some(secret) = read_secret() else { continue };
        let sfp = fingerprint(&secret);
        if stopped_for.as_deref() == Some(sfp.as_str()) {
            continue;
        }
        let id = Config::get_id();
        if id.is_empty() {
            continue;
        }
        let uuid = STANDARD.encode(hbb_common::get_uuid());
        let pfp = permanent_fingerprint();
        match &baseline {
            Some((s, p)) if *s == sfp => {
                if *p != pfp {
                    let body = hbb_common::serde_json::json!({
                        "id": id, "uuid": uuid, "customer_changed": true
                    })
                    .to_string();
                    if post(&secret, body) {
                        log::info!("sai_report: permanent password changed locally; reporting stopped");
                        stopped_for = Some(sfp);
                    }
                    continue;
                }
            }
            _ => {
                baseline = Some((sfp.clone(), pfp));
                last_sent = None;
            }
        }
        let otp = temporary_password();
        if otp.is_empty() {
            continue;
        }
        let due = match &last_sent {
            Some((sent, at)) => *sent != otp || at.elapsed() >= RESEND_EVERY,
            None => true,
        };
        if due {
            let body = hbb_common::serde_json::json!({ "id": id, "uuid": uuid, "otp": otp }).to_string();
            if post(&secret, body) {
                last_sent = Some((otp, std::time::Instant::now()));
            }
        }
    }
}
