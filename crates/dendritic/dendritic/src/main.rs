//! Monolithic dendritic CLI + privileged helper.

mod agent;
mod client;
mod helper;
mod ide;
mod notify;
mod powerd;

use std::path::PathBuf;

use anyhow::Result;
use clap::{Parser, Subcommand};

#[derive(Parser)]
#[command(name = "dendritic", about = "Dendritic CLI + privileged helper")]
struct Cli {
    #[command(subcommand)]
    cmd: Commands,
}

#[derive(Subcommand)]
enum Commands {
    /// Privileged helper (root launchd/systemd)
    Helper {
        #[command(subcommand)]
        cmd: HelperCmd,
    },
    /// User notification (no osascript)
    Notify {
        title: String,
        body: String,
    },
    /// Pass store agents
    Pass {
        #[command(subcommand)]
        cmd: PassCmd,
    },
    /// GPG preset from sops
    Gpg {
        #[command(subcommand)]
        cmd: GpgCmd,
    },
    /// Wi-Fi
    Wifi {
        #[command(subcommand)]
        cmd: WifiCmd,
    },
    /// CLI auth rotation
    Auth {
        #[command(subcommand)]
        cmd: AuthCmd,
    },
    /// Linux power daemon / status
    Power {
        #[arg(long)]
        status: bool,
    },
    /// IDE helpers
    Ide {
        #[command(subcommand)]
        cmd: IdeCmd,
    },
}

#[derive(Subcommand)]
enum HelperCmd {
    /// Run the root helper daemon
    Run {
        #[arg(long, env = "DENDRITIC_HELPER_SOCK")]
        sock: Option<PathBuf>,
    },
    /// Ping a running helper
    Ping,
}


#[derive(Subcommand)]
enum PassCmd {
    Sync,
    Watch,
    Notify,
}

#[derive(Subcommand)]
enum GpgCmd {
    Preset,
}

#[derive(Subcommand)]
enum WifiCmd {
    Ensure,
}

#[derive(Subcommand)]
enum AuthCmd {
    Rotate {
        #[arg(long)]
        auto: bool,
        #[arg(long)]
        yes: bool,
        #[arg(trailing_var_arg = true, allow_hyphen_values = true)]
        extra: Vec<String>,
    },
}

#[derive(Subcommand)]
enum IdeCmd {
    /// Disable Cursor Agent commit/PR attribution
    CursorDisableAttribution,
}

fn main() -> Result<()> {
    let cli = Cli::parse();
    match cli.cmd {
        Commands::Helper { cmd } => match cmd {
            HelperCmd::Run { sock } => helper::run(sock),
            HelperCmd::Ping => client::ping(),
        },
        Commands::Notify { title, body } => notify::show(&title, &body),
        Commands::Pass { cmd } => match cmd {
            PassCmd::Sync => agent::pass_sync(),
            PassCmd::Watch => agent::pass_watch(),
            PassCmd::Notify => agent::pass_notify(),
        },
        Commands::Gpg { cmd } => match cmd {
            GpgCmd::Preset => agent::gpg_preset(),
        },
        Commands::Wifi { cmd } => match cmd {
            WifiCmd::Ensure => agent::wifi_ensure(),
        },
        Commands::Auth { cmd } => match cmd {
            AuthCmd::Rotate { auto, yes, extra } => agent::auth_rotate(auto, yes, &extra),
        },
        Commands::Power { status } => powerd::status_or_run(status),
        Commands::Ide { cmd } => match cmd {
            IdeCmd::CursorDisableAttribution => ide::cursor_disable_attribution(),
        },
    }
}
