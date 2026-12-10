{
  # System toolchain for native-systems-lab (and friends): Clang, CMake/Ninja,
  # LLDB, and the nixpkgs GNUstep/libobjc2 stack. Kept on PATH via Home Manager
  # so the lab repo does not require `nix develop` or its flake to build/IDE.
  flake.modules.nixos.dendritic =
    { lib, ... }:
    {
      # User profiles omit /include by default; link it so Foundation.h is
      # available under /etc/profiles/per-user/<name>/include for clang/CLion.
      config.environment.pathsToLink = [ "/include" ];
    };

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
      baseDev = pkgs.gnustep-base.dev;
      baseLib = pkgs.gnustep-base.lib;
      libobjc = pkgs.gnustep-libobjc;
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
          # NixOS user profiles may not surface /include for compilers yet;
          # pin store paths so clang/CMake/CLion find headers and libs without
          # a project-local flake shell.
          CPATH = "${baseDev}/include:${libobjc}/include";
          CPLUS_INCLUDE_PATH = "${baseDev}/include:${libobjc}/include";
          LIBRARY_PATH = "${baseLib}/lib:${libobjc}/lib";
          CMAKE_INCLUDE_PATH = "${baseDev}/include:${libobjc}/include";
          CMAKE_LIBRARY_PATH = "${baseLib}/lib:${libobjc}/lib";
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
