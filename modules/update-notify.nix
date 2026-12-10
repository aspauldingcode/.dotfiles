# Channel update notifications — community module + kick CLI.
#
# Uses [nixos-update-notify](https://github.com/erichelgeson/nixos-update-notify)
# (our darwin fork): Prometheus `channel_revision` vs the running system's
# nixpkgs revision, then terminal-notifier (macOS) / notify-send (Linux).
# Scheduled via launchd user agent (darwin) or systemd user timer (NixOS).
#
# Hosts still import the flake module (`darwinModules` / `nixosModules`) and
# set `services.nixos-update-notify`. This dendritic bit installs a one-shot
# CLI so you can run the same check without digging for launchctl labels.
{
  flake.modules.homeManager.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      cfg = config.dendritic.updateNotify;
      checkBin = pkgs.writeShellApplication {
        name = "dendritic-update-check";
        runtimeInputs =
          with pkgs;
          [
            coreutils
            curl
            jq
          ]
          ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [ pkgs.terminal-notifier ]
          ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [ pkgs.libnotify ];
        text = ''
          set -euo pipefail
          CHANNEL=${lib.escapeShellArg cfg.channel}
          API_URL="https://prometheus.nixos.org/api/v1/query?query=channel_revision"
          STATE_DIR="''${XDG_STATE_HOME:-$HOME/.local/state}/nixos-update-notify"
          STATE_FILE="$STATE_DIR/last-notified-revision"
          FORCE=false
          for arg in "$@"; do
            case "$arg" in
              --force|-f) FORCE=true ;;
              -h|--help)
                echo "usage: dendritic-update-check [--force]"
                echo "Compare running nixpkgs revision to Prometheus channel tip ($CHANNEL)."
                exit 0
                ;;
            esac
          done

          REMOTE=$(curl -sf "$API_URL" | jq -r --arg c "$CHANNEL" '
            .data.result[] | select(.metric.channel==$c) | .metric.revision
          ')
          if [[ -z $REMOTE || $REMOTE == null ]]; then
            echo "error: no Prometheus revision for channel '$CHANNEL'" >&2
            exit 1
          fi

          if [[ -f /run/current-system/darwin-version.json ]]; then
            LOCAL=$(jq -r '.nixpkgsRevision // empty' /run/current-system/darwin-version.json)
            TITLE="nix-darwin Update Available"
          elif [[ -x /run/current-system/sw/bin/nixos-version ]]; then
            LOCAL=$(/run/current-system/sw/bin/nixos-version --revision)
            TITLE="NixOS Update Available"
          elif command -v nixos-version >/dev/null 2>&1; then
            LOCAL=$(nixos-version --revision)
            TITLE="NixOS Update Available"
          else
            echo "error: cannot read local nixpkgs revision" >&2
            exit 1
          fi

          if [[ -z $LOCAL ]]; then
            echo "error: empty local nixpkgs revision" >&2
            exit 1
          fi

          echo "channel=$CHANNEL local=''${LOCAL:0:12} remote=''${REMOTE:0:12}"
          if [[ $REMOTE == "$LOCAL" ]]; then
            rm -f "$STATE_FILE"
            echo "up to date"
            exit 0
          fi

          mkdir -p "$STATE_DIR"
          if [[ $FORCE != true && -f $STATE_FILE && $(cat "$STATE_FILE") == "$REMOTE" ]]; then
            echo "already notified about ''${REMOTE:0:12}"
            exit 0
          fi

          BODY="New $CHANNEL update: ''${REMOTE:0:12}…"
          if command -v notify-send >/dev/null 2>&1; then
            notify-send --urgency=critical "$TITLE" "$BODY"
          elif command -v terminal-notifier >/dev/null 2>&1; then
            terminal-notifier -title "$TITLE" -message "$BODY" -sound default -timeout 0 >/dev/null
          elif command -v osascript >/dev/null 2>&1; then
            osascript -e "display notification \"$BODY\" with title \"$TITLE\""
          else
            echo "$TITLE: $BODY"
          fi
          printf '%s' "$REMOTE" >"$STATE_FILE"
          echo "notified"
        '';
      };
    in
    {
      options.dendritic.updateNotify = {
        enable = lib.mkEnableOption "Install dendritic-update-check CLI (pairs with services.nixos-update-notify)";
        channel = lib.mkOption {
          type = lib.types.str;
          default = "nixos-26.11";
          description = "Prometheus channel name (must match services.nixos-update-notify.channel).";
        };
      };

      config = lib.mkIf cfg.enable {
        home.packages = [ checkBin ];
      };
    };
}
