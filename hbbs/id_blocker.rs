//! ID blocklist for SAiDesk-Remote Support.
//!
//! A blocked ID cannot register with hbbs (it shows as offline) and nobody can
//! open a connection to it. The list lives in `id_blocklist.txt` in the working
//! directory (one ID per line, `#` starts a comment) and is managed through the
//! loopback admin command `id-blocker` (`idb`), which the web dashboard uses.

use std::collections::BTreeSet;
use std::io::Write;
use std::sync::RwLock;

pub const ID_BLOCKLIST_FILE: &str = "id_blocklist.txt";
pub const BLOCKED_MESSAGE: &str = "This ID has been blocked by the administrator.";

lazy_static::lazy_static! {
    static ref BLOCKED: RwLock<BTreeSet<String>> = RwLock::new(BTreeSet::new());
}

fn normalize(id: &str) -> String {
    id.trim().to_owned()
}

fn valid(id: &str) -> bool {
    !id.is_empty()
        && id.len() <= 64
        && id
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || c == '-' || c == '_' || c == '.' || c == '@')
}

/// Load the list from disk. Call once at start.
pub fn load() {
    let mut set = BTreeSet::new();
    if let Ok(text) = std::fs::read_to_string(ID_BLOCKLIST_FILE) {
        for line in text.lines() {
            let line = line.split('#').next().unwrap_or("").trim();
            if valid(line) {
                set.insert(line.to_owned());
            }
        }
    }
    hbb_common::log::info!("#id-blocklist({}): {}", ID_BLOCKLIST_FILE, set.len());
    if let Ok(mut lock) = BLOCKED.write() {
        *lock = set;
    }
}

fn save(set: &BTreeSet<String>) {
    let tmp = format!("{}.tmp", ID_BLOCKLIST_FILE);
    let result = (|| -> std::io::Result<()> {
        let mut f = std::fs::File::create(&tmp)?;
        writeln!(f, "# Blocked RustDesk IDs, managed by SAiDesk-Remote Support")?;
        for id in set {
            writeln!(f, "{}", id)?;
        }
        f.sync_all()?;
        std::fs::rename(&tmp, ID_BLOCKLIST_FILE)
    })();
    if let Err(err) = result {
        hbb_common::log::error!("failed to save {}: {}", ID_BLOCKLIST_FILE, err);
    }
}

#[inline]
pub fn is_blocked(id: &str) -> bool {
    match BLOCKED.read() {
        Ok(lock) => !lock.is_empty() && lock.contains(id),
        Err(_) => false,
    }
}

pub fn block(id: &str) -> bool {
    let id = normalize(id);
    if !valid(&id) {
        return false;
    }
    if let Ok(mut lock) = BLOCKED.write() {
        lock.insert(id);
        save(&lock);
        return true;
    }
    false
}

pub fn unblock(id: &str) -> bool {
    let id = normalize(id);
    if let Ok(mut lock) = BLOCKED.write() {
        let removed = lock.remove(&id);
        save(&lock);
        return removed;
    }
    false
}

pub fn list() -> Vec<String> {
    BLOCKED
        .read()
        .map(|l| l.iter().cloned().collect())
        .unwrap_or_default()
}

/// Admin command: `idb` lists, `idb <id>` blocks, `idb <id> -` unblocks.
/// Output: first line is the count, then one blocked ID per line.
pub fn command<'a>(mut args: impl Iterator<Item = &'a str>) -> String {
    let mut res = String::new();
    match (args.next(), args.next()) {
        (Some(id), Some("-")) => {
            let ok = unblock(id);
            res.push_str(if ok { "OK\n" } else { "NOT_FOUND\n" });
        }
        (Some(id), _) if !id.is_empty() => {
            let ok = block(id);
            res.push_str(if ok { "OK\n" } else { "INVALID_ID\n" });
        }
        _ => {
            let ids = list();
            res.push_str(&format!("{}\n", ids.len()));
            for id in ids {
                res.push_str(&id);
                res.push('\n');
            }
        }
    }
    res
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn validates_ids() {
        assert!(valid("123456789"));
        assert!(valid("my-pc_01"));
        assert!(!valid(""));
        assert!(!valid("a b"));
        assert!(!valid("x;rm"));
    }
}
