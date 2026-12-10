{
  inputs,
  ...
}:

{
  # Every dendritic NixOS/Darwin host gets the same overlay (zed,
  # vesktop, …). Hosts that already list it are concatenated, not replaced.
  flake.modules.nixos.dendritic.nixpkgs.overlays = [ inputs.self.overlays.default ];
  flake.modules.darwin.dendritic.nixpkgs.overlays = [ inputs.self.overlays.default ];

  flake.overlays.default =
    final: prev:
    let
      unstable = import inputs.nixpkgs-unstable {
        system = prev.stdenv.hostPlatform.system;
        config.allowUnfree = true;
      };

      # nixos-26.05 and nixpkgs-unstable throw on `pkgs.brave` between the Nov
      # 2026 drop and channel propagation of the re-add (NixOS/nixpkgs@f9b44bb).
      bravePinPkgs =
        import
          (builtins.fetchTarball {
            url = "https://github.com/NixOS/nixpkgs/archive/f9b44bb14af83919dd3e79a01a97330d550ab0c3.tar.gz";
            sha256 = "sha256-tveSQ3FAYnTy6RG9uvnX0v33+VTTUgovPAd3g7k1tGs=";
          })
          {
            system = prev.stdenv.hostPlatform.system;
            config = prev.config;
          };
    in
    {
      # NOTE: the pipx 26.05 checkPhase fix lives in modules/python.nix (where
      # pipx is installed) so it applies on every host, not only those importing
      # this overlay.

      dendritic = final.callPackage ../crates/dendritic/_package.nix { };

      lutgen = unstable.lutgen;
      # Latest packaged gowall (v0.2.4, current GitHub release). Recolor uses
      # lutgen-rs (Gaussian Hald CLUT); gowall's Go port stays for the CLI.
      gowall = unstable.gowall;

      # Stdio WWN-MCP (RAG); also installed via programs.wwn-mcp.
      wwn-mcp = inputs.wwn-mcp.packages.${prev.stdenv.hostPlatform.system}.default;

      posit-edit = inputs.posit-edit.packages.${prev.stdenv.hostPlatform.system}.default;

      code-cursor = unstable.code-cursor;
      # nixpkgs renamed antigravity → antigravity-ide (2.x, Antigravity IDE.app).
      antigravity-ide = unstable.antigravity-ide;
      antigravity-ide-fhs =
        if prev.stdenv.hostPlatform.isLinux then unstable.antigravity-ide-fhs else unstable.antigravity-ide;
      antigravity = final.antigravity-ide;
      antigravity-fhs = final.antigravity-ide-fhs;
      zed-editor = unstable.zed-editor;
      zed-editor-fhs =
        if prev.stdenv.hostPlatform.isLinux then unstable.zed-editor-fhs else unstable.zed-editor;
      spotify = unstable.spotify;
      vesktop = unstable.vesktop;
      firefox = unstable.firefox;

      # Prefer current mas from unstable when 26.11 lags.
      mas = unstable.mas;

      # Determinate Nix emits activity/result types (e.g. 10113/10111) that
      # stock nom 2.2.0 on 26.05 rejects → `ParseNixJSONMessageError` spam in
      # `nh` (nix-output-monitor). Unstable carries nixpkgs#576147 / nom#321.
      nix-output-monitor = unstable.nix-output-monitor;

      # 26.05 pins Toolbox 3.1.0 whose JetBrains CDN URL 404s; unstable has
      # a current release on download.jetbrains.com.
      jetbrains-toolbox = unstable.jetbrains-toolbox;

      brave = bravePinPkgs.brave;
      brave-origin = bravePinPkgs.brave-origin;

      # VS Code 1.144+ on Darwin ships ripgrep under node_modules.asar.unpacked;
      # nixpkgs postPatch still chmods the legacy node_modules path (build fails).
      vscode = prev.vscode.overrideAttrs (old: {
        postPatch =
          if prev.stdenv.hostPlatform.isDarwin then
            ''
              rg=""
              for cand in \
                Contents/Resources/app/node_modules/@vscode/ripgrep/bin/rg \
                Contents/Resources/app/node_modules.asar.unpacked/@vscode/ripgrep/bin/rg
              do
                if [ -f "$cand" ]; then rg="$cand"; break; fi
              done
              if [ -n "$rg" ]; then chmod +x "$rg"; fi
            ''
          else
            (old.postPatch or "");
      });

      beeper =
        if prev.stdenv.hostPlatform.isDarwin then
          let
            pname = "beeper";
            version = "4.2.770";

            src =
              if prev.stdenv.hostPlatform.system == "aarch64-darwin" then
                prev.fetchurl {
                  url = "https://beeper-desktop.download.beeper.com/builds/Beeper-${version}-arm64-mac.zip";
                  hash = "sha256-zQPhAp0H3/NN2Ccr85qEbK+4sFG5iCMWJx0TcAfqpXQ=";
                }
              else if prev.stdenv.hostPlatform.system == "x86_64-darwin" then
                prev.fetchurl {
                  url = "https://beeper-desktop.download.beeper.com/builds/Beeper-${version}-mac.zip";
                  hash = "sha256-BVkOWiccjckJOw2ZyW4KIUWMLFEaGJEMmOSysTl3K38=";
                }
              else
                throw "Unsupported macOS architecture for Beeper";
          in
          prev.stdenvNoCC.mkDerivation {
            inherit pname version src;

            nativeBuildInputs = [
              prev.unzip
              prev.makeWrapper
            ];

            sourceRoot = ".";

            installPhase = ''
              runHook preInstall

              mkdir -p $out/Applications
              cp -r "Beeper Desktop.app" $out/Applications/

              mkdir -p $out/bin
              makeWrapper "$out/Applications/Beeper Desktop.app/Contents/MacOS/Beeper Desktop" $out/bin/beeper

              runHook postInstall
            '';

            meta = prev.beeper.meta // {
              platforms = prev.lib.platforms.linux ++ prev.lib.platforms.darwin;
            };
          }
        else
          unstable.beeper;
    };
}
