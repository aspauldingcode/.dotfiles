//! User-space notifications via terminal-notifier / notify-send / osascript.

use std::path::PathBuf;
use std::process::Command;

use anyhow::{bail, Context, Result};

pub fn show(title: &str, body: &str) -> Result<()> {
    if let Some(bin) = find_bin("terminal-notifier") {
        let status = Command::new(bin)
            .args(["-title", title, "-message", body])
            .status()
            .context("terminal-notifier")?;
        if status.success() {
            return Ok(());
        }
    }
    if let Some(bin) = find_bin("notify-send") {
        let status = Command::new(bin)
            .args([title, body])
            .status()
            .context("notify-send")?;
        if status.success() {
            return Ok(());
        }
    }
    if let Some(bin) = find_bin("osascript") {
        let script = format!(
            "display notification \"{}\" with title \"{}\"",
            escape_osascript(body),
            escape_osascript(title)
        );
        let status = Command::new(bin)
            .args(["-e", &script])
            .status()
            .context("osascript")?;
        if status.success() {
            return Ok(());
        }
        bail!("osascript notification failed: {status}");
    }
    bail!("no notification backend (terminal-notifier / notify-send / osascript)");
}

fn find_bin(name: &str) -> Option<PathBuf> {
    let path = std::env::var_os("PATH")?;
    for dir in std::env::split_paths(&path) {
        let cand = dir.join(name);
        if cand.is_file() {
            return Some(cand);
        }
    }
    // Absolute fallbacks for launchd/minimal PATH
    for cand in [
        PathBuf::from(format!("/usr/bin/{name}")),
        PathBuf::from(format!("/bin/{name}")),
        PathBuf::from(format!("/run/current-system/sw/bin/{name}")),
        PathBuf::from(format!(
            "/etc/profiles/per-user/8amps/bin/{name}"
        )),
    ] {
        if cand.is_file() {
            return Some(cand);
        }
    }
    None
}

fn escape_osascript(s: &str) -> String {
    s.replace('\\', "\\\\").replace('"', "\\\"")
}
