//! Where the app keeps what it writes (ADR 0002). The core is installed system-wide and treated as read-only;
//! everything writable — settings, history, community viewers, cache — lives in the user's XDG zone, resolved
//! by Tauri from the app identifier. The fork renamed the identifier from the upstream author's to
//! `stellar-visor`; migrate_legacy moves an old copy of the directories to the new name once, on the first
//! start under the new identifier.

use std::fs;
use std::path::{Path, PathBuf};

/// The identifier the app carried before the fork renamed it.
const OLD_ID: &str = "com.estebanarosemena.stellarvisor";
/// The fork's own identifier: the user zone is named after it.
const NEW_ID: &str = "stellar-visor";

/// The old and new copy of a directory under a base (a data or config home): (old, new).
fn legacy_pair(base: &Path) -> (PathBuf, PathBuf) {
    (base.join(OLD_ID), base.join(NEW_ID))
}

/// Move old to new, once: nothing happens when new already exists or old is missing.
fn migrate(old: &Path, new: &Path) -> std::io::Result<()> {
    if !old.exists() || new.exists() {
        return Ok(());
    }
    fs::rename(old, new)
}

fn home() -> PathBuf {
    std::env::var_os("HOME")
        .or_else(|| std::env::var_os("USERPROFILE"))
        .map(PathBuf::from)
        .unwrap_or_default()
}

/// The XDG data base: $XDG_DATA_HOME, or the platform default (~/.local/share on Linux).
fn data_home() -> PathBuf {
    if let Some(p) = std::env::var_os("XDG_DATA_HOME") {
        return PathBuf::from(p);
    }
    #[cfg(target_os = "windows")]
    if let Some(p) = std::env::var_os("LOCALAPPDATA") {
        return PathBuf::from(p);
    }
    #[cfg(target_os = "macos")]
    return home().join("Library").join("Application Support");
    home().join(".local").join("share")
}

/// The XDG config base: $XDG_CONFIG_HOME, or the platform default (~/.config on Linux).
fn config_home() -> PathBuf {
    if let Some(p) = std::env::var_os("XDG_CONFIG_HOME") {
        return PathBuf::from(p);
    }
    #[cfg(target_os = "windows")]
    if let Some(p) = std::env::var_os("APPDATA") {
        return PathBuf::from(p);
    }
    #[cfg(target_os = "macos")]
    return home().join("Library").join("Application Support");
    home().join(".config")
}

/// Called at start: moves the old data and config directories to the fork's own names.
pub fn migrate_legacy() {
    for base in [data_home(), config_home()] {
        let (old, new) = legacy_pair(&base);
        let _ = migrate(&old, &new);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn tmp_base(name: &str) -> PathBuf {
        let p = std::env::temp_dir().join(format!("sv-paths-test-{}-{}", std::process::id(), name));
        let _ = fs::remove_dir_all(&p);
        fs::create_dir_all(&p).unwrap();
        p
    }

    #[test]
    fn moves_the_old_copy() {
        let base = tmp_base("move");
        let old = base.join("old");
        fs::create_dir_all(&old).unwrap();
        fs::write(old.join("data.json"), "{\"sr.recent\":[1,2]}").unwrap();
        let new = base.join("new");
        migrate(&old, &new).unwrap();
        assert!(!old.exists());
        assert_eq!(fs::read_to_string(new.join("data.json")).unwrap(), "{\"sr.recent\":[1,2]}");
        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn keeps_the_new_copy_when_both_exist() {
        let base = tmp_base("both");
        let old = base.join("old");
        let new = base.join("new");
        fs::create_dir_all(&old).unwrap();
        fs::create_dir_all(&new).unwrap();
        fs::write(old.join("old.txt"), "old").unwrap();
        fs::write(new.join("new.txt"), "new").unwrap();
        migrate(&old, &new).unwrap();
        assert_eq!(fs::read_to_string(new.join("new.txt")).unwrap(), "new");
        assert_eq!(fs::read_to_string(old.join("old.txt")).unwrap(), "old");
        let _ = fs::remove_dir_all(&base);
    }

    #[test]
    fn does_nothing_when_old_is_missing() {
        let base = tmp_base("none");
        let old = base.join("old");
        let new = base.join("new");
        migrate(&old, &new).unwrap();
        assert!(!new.exists());
        let _ = fs::remove_dir_all(&base);
    }
}