//! Root privileged helper daemon (allowlisted IPC; ping for now).

use std::path::PathBuf;

use anyhow::{bail, Context, Result};
use dendritic_ipc::{
    authorize_peer, bind_listener, peer_cred, read_msg, write_msg, Request, Response, DEFAULT_SOCK,
};

fn handle(req: Request) -> Response {
    match req {
        Request::Ping { id } => Response::ok(id, serde_json::json!({"pong": true})),
    }
}

pub fn run(sock: Option<PathBuf>) -> Result<()> {
    if unsafe { libc::geteuid() } != 0 {
        bail!("dendritic helper must run as root (launchd daemon / systemd)");
    }
    let path = sock.unwrap_or_else(|| PathBuf::from(DEFAULT_SOCK));
    let listener = bind_listener(&path).with_context(|| format!("bind {}", path.display()))?;
    eprintln!("dendritic-helper: listening on {}", path.display());

    for conn in listener.incoming() {
        let mut stream = match conn {
            Ok(s) => s,
            Err(e) => {
                eprintln!("dendritic-helper: accept: {e}");
                continue;
            }
        };
        let peer = match peer_cred(&stream) {
            Ok(p) => p,
            Err(e) => {
                eprintln!("dendritic-helper: peercred: {e}");
                continue;
            }
        };
        if let Err(e) = authorize_peer(peer) {
            let _ = write_msg(&mut stream, &Response::err(0, e.to_string()));
            continue;
        }
        let req: Request = match read_msg(&mut stream) {
            Ok(r) => r,
            Err(e) => {
                eprintln!("dendritic-helper: read: {e}");
                continue;
            }
        };
        let resp = handle(req);
        if let Err(e) = write_msg(&mut stream, &resp) {
            eprintln!("dendritic-helper: write: {e}");
        }
    }
    Ok(())
}
