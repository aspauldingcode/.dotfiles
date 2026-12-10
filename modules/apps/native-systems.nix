{
  # System toolchain for native-systems-lab (and friends): Clang, CMake/Ninja,
  # LLDB, and the nixpkgs GNUstep/libobjc2 stack. Kept on PATH via Home Manager
  # so the lab repo does not require `nix develop` or its flake to build/IDE.
  flake.modules.homeManager.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      cfg = config.dendritic.apps.nativeSystems;
      gnustepSh = "${pkgs.gnustep-make}/share/GNUstep/Makefiles/GNUstep.sh";
    in
    {
      options.dendritic.apps.nativeSystems = {
        enable = lib.mkEnableOption "C/C++/ObjC/ObjC++ toolchain on PATH (native-systems-lab without flake shells)";
      };

      config = lib.mkIf cfg.enable {
        # Omit gnustep-gui: it ships a second GNUstep.conf and collides with
        # gnustep-base in home-manager's buildEnv. Lab capstone does not link GUI.
        # Explicit .dev / .lib: HM's buildEnv only links default outputs, and
        # Foundation.h / libgnustep-base live in those split outputs.
        home.packages = with pkgs; [
          clang
          llvm
          lldb
          cmake
          ninja
          pkg-config
          clang-tools
          gnustep-make
          gnustep-libobjc
          gnustep-base
          gnustep-base.dev
          gnustep-base.lib
        ];

        home.sessionVariables = {
          CC = "clang";
          CXX = "clang++";
          # Matches libobjc2 / gnustep-base from nixpkgs; CMake also sets these
          # per-target, but doctor and ad-hoc clang .m builds need them in env.
          OBJCFLAGS = "-fobjc-runtime=gnustep-2.2 -fblocks -fconstant-string-class=NSConstantString";
        };

        programs.zsh.initContent = lib.mkAfter ''
          # GNUstep library/header layout for ObjC without a project-local nix shell.
          if [ -f ${lib.escapeShellArg gnustepSh} ]; then
            # shellcheck disable=SC1090
            . ${lib.escapeShellArg gnustepSh}
          fi
        '';
      };
    };
}
