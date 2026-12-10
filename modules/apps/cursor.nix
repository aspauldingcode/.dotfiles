{
  flake.modules.homeManager.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      cfg = config.dendritic.apps.cursor;

      # ── Derive settings & extensions from Antigravity (1:1) ──────
      # Antigravity uses programs.vscode, which Stylix auto-themes.
      # Cursor reuses the exact same resolved settings + extensions
      # so both editors are always visually identical.
      sharedSettings = config.programs.vscode.profiles.default.userSettings;
      sharedExtensions = config.programs.vscode.profiles.default.extensions;

      disableAttributionScript = pkgs.writeText "cursor-disable-attribution.py" (
        builtins.readFile ../pkgs/scripts/cursor-disable-attribution.py
      );

      # Always-apply agent rule: never inject Cursor credit trailers.
      noAttributionRule = ../../.cursor/rules/no-cursor-attribution.mdc;

      # Build extension symlinks by reading each extension's directory
      extensionFiles = lib.foldl' (
        acc: ext:
        let
          extPath = "${ext}/share/vscode/extensions";
          dirs = builtins.attrNames (builtins.readDir extPath);
        in
        acc
        // (lib.listToAttrs (
          map (dir: {
            name = ".cursor/extensions/${dir}";
            value = {
              source = "${extPath}/${dir}";
            };
          }) dirs
        ))
      ) { } sharedExtensions;
    in
    {
      imports = [
        ./_vscode-common.nix
        ./_ide-mcp.nix
      ];
      options.dendritic.apps.cursor = {
        enable = lib.mkEnableOption "Cursor IDE";
      };

      config = lib.mkIf cfg.enable {
        home.packages = [
          # Linux: patchelf'd `code-cursor`, not `code-cursor-fhs`.
          # buildFHSEnv/bwrap sets PR_SET_NO_NEW_PRIVS on the whole tree, so
          # sudo/nh from the agent or integrated terminal fail. Native
          # extension .so files still resolve via programs.nix-ld.
          pkgs.code-cursor
        ]
        ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
          # nixpkgs only installs the native 1024² PNG into hicolor, but
          # hicolor's index.theme has no 1024x1024/apps entry — fuzzel (and
          # other themed launchers) skip it. Ship standard Application sizes.
          (pkgs.runCommand "cursor-hicolor-icons" { nativeBuildInputs = [ pkgs.imagemagick ]; } ''
            src=${pkgs.code-cursor}/share/pixmaps/cursor.png
            for sz in 16 24 32 48 64 128 256 512; do
              mkdir -p "$out/share/icons/hicolor/''${sz}x''${sz}/apps"
              magick "$src" -resize "''${sz}x''${sz}" \
                "$out/share/icons/hicolor/''${sz}x''${sz}/apps/cursor.png"
            done
          '')
        ];

        # Link derived extensions (symlinks)
        home.file =
          extensionFiles
          // {
            # Always-on: never Co-authored-by / Made-with Cursor in commits/PRs.
            ".cursor/rules/no-cursor-attribution.mdc".source = noAttributionRule;
            # Global CLI attribution off (project override: repo `.cursor/cli.json`).
            ".cursor/cli-config.json" = {
              force = true;
              text = builtins.toJSON {
                version = 1;
                attribution = {
                  attributeCommitsToAgent = false;
                  attributePRsToAgent = false;
                };
              };
            };
          }
          // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
            "Library/Application Support/Cursor/User/settings.json" = {
              force = true;
              text = builtins.toJSON sharedSettings;
            };
          }
          // lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
            # On Linux, Cursor reads user settings from the XDG config dir
            # (~/.config/Cursor/User), NOT ~/.cursor/User. Writing only the
            # latter left the real settings file (with the Stylix colorTheme)
            # unmanaged, so Stylix never applied. Write both paths — the XDG
            # one is authoritative and needs `force` since Cursor may have
            # already created a plain settings.json there.
            ".config/Cursor/User/settings.json" = {
              force = true;
              text = builtins.toJSON sharedSettings;
            };
            ".cursor/User/settings.json".text = builtins.toJSON sharedSettings;
          };

        # Attribution UI toggle is NOT in settings.json — it lives in
        # state.vscdb as cursor/attributeCommitsToAgent + attributePRsToAgent.
        home.activation.cursorDisableAttribution = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          ${
            lib.getExe (pkgs.callPackage ../../crates/dendritic/_package.nix { })
          } ide cursor-disable-attribution \
            || ${pkgs.python3}/bin/python3 ${disableAttributionScript}
        '';
      };
    };

  # Dock registration: Cursor owns its dock entry (order 160 in `dock.nix`).
  flake.modules.darwin.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      user = config.system.primaryUser;
      cursorEnabled = config.home-manager.users.${user}.dendritic.apps.cursor.enable or false;
    in
    lib.mkIf cursorEnabled {
      dendritic.dock.apps = lib.mkOrder 160 [
        "${pkgs.code-cursor}/Applications/Cursor.app"
      ];
    };
}
