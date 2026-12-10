{
  inputs,
  pkgs,
  lib,
  config,
  ...
}:

{
  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.allowBroken = true;

  imports = [
    inputs.determinate-nix.darwinModules.default
    inputs.nixos-update-notify.darwinModules.default
    "${inputs.nix-darwin-fork}/modules/services/plugin-playground"
    {
      config = {
        services.plugin-playground = {
          enable = false;
          package = inputs.plugin-playground.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
        nixpkgs.hostPlatform = "aarch64-darwin";
        nixpkgs.overlays = [
          inputs.self.overlays.default
        ];
        system.primaryUser = "8amps";
        networking.hostName = "mba";
        system.stateVersion = 5;
        dendritic.macosSettings.enable = true;
        system.defaults = lib.mkIf config.dendritic.macosSettings.enable {
          dock.show-recents = false;
          finder.AppleShowAllFiles = true;
          finder.ShowPathbar = true;
          finder.ShowStatusBar = true;
        };

        # Community notifier (launchd): Prometheus channel tip vs running
        # nixpkgs revision → terminal-notifier. Pair with dendritic.updateNotify.
        services.nixos-update-notify = {
          enable = true;
          channel = "nixos-26.11";
        };

        # Root helper: one-time trust for privileged ops (no osascript passwords).
        dendritic.helper.enable = true;

        documentation.enable = lib.mkForce false;
        documentation.man.enable = lib.mkForce false;
        documentation.doc.enable = lib.mkForce false;
        documentation.info.enable = false;

        environment.systemPackages = [
          pkgs.socat
        ];

        # Determinate owns /etc/nix/nix.conf (`nix.enable = false`). Custom
        # knobs must go through determinateNix.customSettings → nix.custom.conf.
        # Plain `nix.settings` is a no-op here and never silenced warn-dirty.
        determinateNix.customSettings = {
          warn-dirty = false;
          trusted-users = [
            "@wheel"
            "root"
            "8amps"
          ];
          # Keep cache.nixos.org explicit; FlakeHub is already in Determinate's
          # base nix.conf as extra-substituters / extra-trusted-*.
          substituters = [
            "https://cache.nixos.org"
            "https://cache.flakehub.com"
          ];
          trusted-public-keys = [
            "cache.nixos.org-1:6NCHdD59X431o0gWypbMrAURkbJ16ZPMQFGspcDShjY="
            "cache.flakehub.com-3:hJuILl5sVK4iKm86JzgdXW12Y2Hwd5G07qKtHTOcDCM="
            "cache.flakehub.com-4:Asi8qIv291s0aYLyH6IOnr5Kf6+OF14WVjkE6t3xMio="
            "cache.flakehub.com-5:zB96CRlL7tiPtzA9/WKyPkp3A2vqxqgdgyTVNGShPDU="
            "cache.flakehub.com-6:W4EGFwAGgBj3he7c5fNh9NkOXw0PUVaxygCVKeuvaqU="
            "cache.flakehub.com-7:mvxJ2DZVHn/kRxlIaxYNMuDG1OvMckZu32um1TadOR8="
            "cache.flakehub.com-8:moO+OVS0mnTjBTcOUh2kYLQEd59ExzyoW1QgQ8XAARQ="
            "cache.flakehub.com-9:wChaSeTI6TeCuV/Sg2513ZIM9i0qJaYsF+lZCXg0J6o="
            "cache.flakehub.com-10:2GqeNlIp6AKp4EF2MVbE1kBOp9iBSyo0UPR9KoR0o1Y="
          ];
        };

        security.pam.services.sudo_local.touchIdAuth = true;
        security.pam.services.sudo_local.reattach = true;

        # Disable Gatekeeper declaratively
        system.activationScripts.disableGatekeeper.text = ''
          echo "Disabling Gatekeeper..."
          /usr/sbin/spctl --master-disable
        '';

        # Keep HotSpot/JBR usable on Apple Silicon while SIP and AMFI are
        # deliberately disabled.  Without this companion boot argument, macOS
        # rejects the JVM's writable/executable code-cache pages and Java apps
        # abort in CodeHeap::allocate during startup.
        system.activationScripts.jvmWithDisabledSip.text = ''
          current_boot_args="$(/usr/sbin/nvram boot-args 2>/dev/null | /usr/bin/sed 's/^boot-args[[:space:]]*//')"
          case " $current_boot_args " in
            *" ipc_control_port_options=0 "*) ;;
            *)
              /usr/sbin/nvram boot-args="$current_boot_args ipc_control_port_options=0"
              echo "Added ipc_control_port_options=0 for JVM compatibility with disabled SIP."
              ;;
          esac
        '';

        # Vendor copies (not Nix) the user asked gone. Re-run on every switch
        # so they stay deleted if something drops them back in /Applications.
        system.activationScripts.purgeUnwantedApps.text = ''
          echo "purging unwanted vendor apps"
          /usr/bin/killall \
            CrystalFetch Kiru krita Linear "Muse Hub" Obsidian okular Okular \
            Wireshark RustRover CLion Zed OrbStack 2>/dev/null || true
          for app in \
            CrystalFetch Kiru krita Linear "Muse Hub" Obsidian okular Okular \
            Wireshark RustRover CLion Zed OrbStack
          do
            rm -rf "/Applications/$app.app" "/Users/8amps/Applications/$app.app" || true
          done
          rm -rf /Applications/TeX /usr/local/texlive /Library/TeX || true
          rm -f /etc/paths.d/TeX /etc/manpaths.d/TeX || true
          /bin/launchctl bootout system/org.wireshark.ChmodBPF >/dev/null 2>&1 || true
          /bin/launchctl bootout system/com.muse.authservice >/dev/null 2>&1 || true
          rm -f /Library/LaunchDaemons/org.wireshark.ChmodBPF.plist || true
          rm -f /Library/LaunchDaemons/com.muse.authservice.plist || true
          rm -f /Library/PrivilegedHelperTools/com.muse.authservice || true
          rm -rf "/Library/Application Support/Wireshark" || true
          rm -rf \
            /Users/8amps/.orbstack \
            /Users/8amps/.config/zed \
            /Users/8amps/.zed \
            "/Users/8amps/Library/Application Support/Kiru" \
            "/Users/8amps/Library/Application Support/krita" \
            "/Users/8amps/Library/Application Support/Krita" \
            "/Users/8amps/Library/Application Support/Muse Hub" \
            "/Users/8amps/Library/Application Support/obsidian" \
            "/Users/8amps/Library/Application Support/Obsidian" \
            "/Users/8amps/Library/Application Support/Linear" \
            "/Users/8amps/Library/Application Support/Wireshark" \
            "/Users/8amps/Library/Application Support/Zed" \
            /Users/8amps/Library/Caches/Zed \
            /Users/8amps/Library/Logs/Zed \
            /Users/8amps/Library/Application\ Support/JetBrains/CLion* \
            /Users/8amps/Library/Application\ Support/JetBrains/RustRover* \
            /Users/8amps/Library/Caches/JetBrains/CLion* \
            /Users/8amps/Library/Caches/JetBrains/RustRover* \
            /Users/8amps/Library/Logs/JetBrains/CLion* \
            /Users/8amps/Library/Logs/JetBrains/RustRover* \
            || true
        '';

        users.users."8amps" = {
          name = "8amps";
          home = "/Users/8amps";
          shell = pkgs.zsh;
        };
      };
    }

    # 2. Import Home Manager
    inputs.home-manager.darwinModules.home-manager

    # 3. Pull in the merged Dendritic feature module
    inputs.self.modules.darwin.dendritic

    # 4. Configure Home Manager
    {
      home-manager.useGlobalPkgs = true;
      home-manager.useUserPackages = true;
      # Force-replace conflicts: delete the live file, do not keep a .backup.
      home-manager.backupFileExtension = lib.mkForce "backup";
      home-manager.backupCommand = lib.mkForce ''rm -f -- "$1"'';

      home-manager.extraSpecialArgs = { inherit inputs; };
      home-manager.users."8amps" =
        {
          config,
          lib,
          pkgs,
          ...
        }:
        {
          gtk.gtk4.theme = null;
          manual.manpages.enable = false;
          manual.html.enable = false;
          manual.json.enable = false;

          # Wawona login agents (compositorhost/menubar) were KeepAlive crash loops
          # from Xcode Debug installs. Keep them unloaded across rebuilds.
          home.activation.disableWawonaAgents = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
            uid="$(${pkgs.coreutils}/bin/id -u)"
            domain="gui/$uid"
            agentsDir="${config.home.homeDirectory}/Library/LaunchAgents"
            for agent in \
              com.aspauldingcode.wawona.compositorhost \
              com.aspauldingcode.wawona.menubar \
              com.aspauldingcode.wawona.applaunch \
              com.aspauldingcode.wawona \
              com.aspaulding.wawona
            do
              /bin/launchctl bootout "$domain/$agent" >/dev/null 2>&1 || true
              /bin/rm -f "$agentsDir/$agent.plist" >/dev/null 2>&1 || true
            done
          '';

          imports = [
            inputs.self.modules.homeManager.dendritic
          ];
          home.username = "8amps";
          home.homeDirectory = "/Users/8amps";
          home.stateVersion = "24.11";

          # ── App Linking ─────────────────────────────────────────────
          targets.darwin.copyApps.enable = false;
          targets.darwin.linkApps.enable = true;

          # ── Feature Toggles ─────────────────────────────────────────
          dendritic.apps.ghostty.enable = true;
          dendritic.apps.antigravity.enable = false;
          dendritic.apps.cursor.enable = true;
          dendritic.apps.zed.enable = false;
          dendritic.apps.beeper.enable = false;
          dendritic.apps.jetbrains.enable = true;
          dendritic.apps.brave.enable = false;
          dendritic.apps.firefox.enable = false;
          dendritic.apps.spotify.enable = false;
          dendritic.apps.prismlauncher.enable = false;
          dendritic.apps.pass.enable = true;
          dendritic.apps.pass.fingerprint = "80AB4D8EFE29CE2ABD3BD0445C04154FC8950A8B";
          dendritic.wifi.enable = true;
          dendritic.ssh.enable = true;
          dendritic.helper.enable = true;
          dendritic.autoApply.enable = true;
          dendritic.autoApply.host = "mba";
          dendritic.autoApply.flakeRoot = "/etc/nix-darwin/.dotfiles";
          dendritic.updateNotify.enable = true;
          dendritic.updateNotify.channel = "nixos-26.11";
          dendritic.python.enable = true;
        };
    }

    # 5. Mac App Store — native programs.mas (nix-darwin 26.11+)
    {
      programs.mas = {
        enable = true;
        # pkgs.mas is overlaid from nixpkgs-unstable (7.x)
        update = true;
        cleanup = true;

        packages = {
          Xcode = 497799835;

          # Safari extensions (mas installs them like apps; enable in
          # Safari → Settings → Extensions)
          Momentum = 1564329434;
          "uBlock Origin Lite" = 6745342698;
          "SponsorBlock for Safari" = 1573461917;
          "Dark Reader for Safari" = 1438243180;
        };
      };
    }
  ];
}
