{
  flake.modules.homeManager.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      palette = import ../_default-palette.nix { inherit lib; };
      c = palette.colors;
    in
    {
      config = {
        home.activation.signVesktopApp = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
          lib.hm.dag.entryAfter [ "linkGeneration" ] ''
            _app="$HOME/Applications/Home Manager Apps/Vesktop.app"
            if [ ! -e "$_app" ]; then
              :
            elif [ -L "$_app" ]; then
              _target="$(${pkgs.coreutils}/bin/readlink "$_app")"
              case "$_target" in
                /nix/store/*) ;;
                *)
                  /usr/bin/codesign --force --sign - "$_target"
                  ;;
              esac
            elif [ -d "$_app" ]; then
              /usr/bin/codesign --force --sign - "$_app"
            fi
          ''
        );

        programs.vesktop = {
          enable = true;

          settings = {
            arRPC = true;
            checkUpdates = false;
            hardwareAcceleration = true;
            minimizeToTray = false;
            tray = false;
            splashTheming = true;
            staticTitle = true;
            discordBranch = "stable";
            splashBackground = "#${c.base00}";
            splashColor = "#${c.base0D}; --fg-semi-trans: transparent";
          };

          vencord.settings = {
            autoUpdate = false;
            autoUpdateNotification = false;
            notifyAboutUpdates = false;
            useQuickCss = false;
            enabledThemes = lib.mkForce [ ];

            plugins = {
              MessageLogger = {
                enabled = true;
                ignoreSelf = true;
              };
              NoDevtoolsWarning.enabled = true;
              SilentTyping.enabled = true;
              FakeNitro.enabled = true;
            };
          };
        };
      };
    };

  flake.modules.darwin.dendritic =
    {
      pkgs,
      lib,
      ...
    }:
    {
      dendritic.dock.apps = lib.mkOrder 130 [
        "${pkgs.vesktop}/Applications/Vesktop.app"
      ];
    };
}
