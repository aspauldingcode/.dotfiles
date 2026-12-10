# Automatic GitHub sync + flake update + nh switch.
#
# Policy: the live clone is owned by auto-apply (pull-focused). Local edits
# should be committed/pushed via normal git, then this service pulls and applies.
{
  flake.modules.homeManager.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      cfg = config.dendritic.autoApply;
      applyBin = pkgs.writeShellApplication {
        name = "dendritic-auto-apply";
        runtimeInputs = with pkgs; [
          coreutils
          git
          nix
          nh
          util-linux
        ];
        text = ''
          set -euo pipefail
          ROOT=${lib.escapeShellArg cfg.flakeRoot}
          HOST=${lib.escapeShellArg cfg.host}
          DO_FLAKE_UPDATE=${lib.escapeShellArg (lib.boolToString cfg.flakeUpdate)}
          LOG="''${XDG_STATE_HOME:-$HOME/.local/state}/dendritic/auto-apply.log"
          LOCK="''${XDG_RUNTIME_DIR:-/tmp}/dendritic-auto-apply.lock"
          mkdir -p "$(dirname "$LOG")"

          exec 9>"$LOCK"
          if ! flock -n 9; then
            echo "$(date -Iseconds) skip: another apply holds the lock" >>"$LOG"
            exit 0
          fi

          cd "$ROOT"
          if [[ ! -d .git ]]; then
            echo "$(date -Iseconds) error: $ROOT is not a git checkout" >>"$LOG"
            exit 1
          fi

          if [[ -n "$(git status --porcelain 2>/dev/null || true)" ]]; then
            echo "$(date -Iseconds) skip: dirty working tree" >>"$LOG"
            exit 0
          fi

          echo "$(date -Iseconds) pull --ff-only" >>"$LOG"
          if ! git pull --ff-only origin "$(git rev-parse --abbrev-ref HEAD)" >>"$LOG" 2>&1; then
            echo "$(date -Iseconds) skip: pull failed (non-ff or network)" >>"$LOG"
            exit 0
          fi

          if [[ "$DO_FLAKE_UPDATE" == "true" ]]; then
            echo "$(date -Iseconds) nix flake update" >>"$LOG"
            nix flake update >>"$LOG" 2>&1 || {
              echo "$(date -Iseconds) warn: flake update failed; continuing with lock" >>"$LOG"
            }
          fi

          echo "$(date -Iseconds) nh switch host=$HOST" >>"$LOG"
          if [[ "$(uname -s)" == "Darwin" ]]; then
            nh darwin switch -H "$HOST" "$ROOT" >>"$LOG" 2>&1
          else
            if command -v dendritic-os-switch >/dev/null 2>&1; then
              dendritic-os-switch "$HOST" >>"$LOG" 2>&1
            else
              nh os switch -H "$HOST" "$ROOT" >>"$LOG" 2>&1
            fi
          fi
          echo "$(date -Iseconds) ok" >>"$LOG"
        '';
      };
    in
    {
      options.dendritic.autoApply = {
        enable = lib.mkEnableOption "git-sync + periodic flake update + nh switch";
        flakeRoot = lib.mkOption {
          type = lib.types.str;
          # Hosts should set this explicitly (macOS vs NixOS paths differ).
          default = "/etc/nix-darwin/.dotfiles";
          description = "Absolute path to the live dendritic flake checkout.";
        };
        uri = lib.mkOption {
          type = lib.types.str;
          default = "git@github.com:aspauldingcode/.dotfiles.git";
          description = "Git remote URI used by services.git-sync when cloning.";
        };
        host = lib.mkOption {
          type = lib.types.str;
          default = "mba";
          description = "nh -H host attribute.";
        };
        gitSyncInterval = lib.mkOption {
          type = lib.types.ints.positive;
          default = 300;
          description = "git-sync interval seconds.";
        };
        applyIntervalSeconds = lib.mkOption {
          type = lib.types.ints.positive;
          default = 900;
          description = "How often to run flake update + nh switch.";
        };
        flakeUpdate = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Run `nix flake update` before each switch.";
        };
      };

      config = lib.mkIf cfg.enable {
        home.packages = [ applyBin ];

        services.git-sync = {
          enable = true;
          repositories.dotfiles = {
            path = cfg.flakeRoot;
            uri = cfg.uri;
            interval = cfg.gitSyncInterval;
          };
        };

        launchd.agents.dendritic-auto-apply = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
          enable = true;
          config = {
            Label = "com.aspauldingcode.dendritic-auto-apply";
            ProgramArguments = [ "${applyBin}/bin/dendritic-auto-apply" ];
            RunAtLoad = true;
            StartInterval = cfg.applyIntervalSeconds;
            StandardOutPath = "${config.home.homeDirectory}/.local/state/dendritic/auto-apply.launchd.out.log";
            StandardErrorPath = "${config.home.homeDirectory}/.local/state/dendritic/auto-apply.launchd.err.log";
          };
        };

        systemd.user.services.dendritic-auto-apply = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
          Unit.Description = "Dendritic auto flake update + nh switch";
          Service = {
            Type = "oneshot";
            ExecStart = "${applyBin}/bin/dendritic-auto-apply";
          };
        };
        systemd.user.timers.dendritic-auto-apply = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
          Unit.Description = "Timer for dendritic auto-apply";
          Timer = {
            OnBootSec = "2m";
            OnUnitActiveSec = "${toString cfg.applyIntervalSeconds}s";
            Persistent = true;
          };
          Install.WantedBy = [ "timers.target" ];
        };
      };
    };
}
