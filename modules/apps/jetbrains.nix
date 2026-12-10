{
  flake.modules.homeManager.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      cfg = config.dendritic.apps.jetbrains;
    in
    {
      options.dendritic.apps.jetbrains = {
        enable = lib.mkEnableOption "JetBrains Toolbox (IDEs installed outside Nix)";
      };

      config = lib.mkIf cfg.enable {
        home.packages = with pkgs; [
          jetbrains-toolbox
        ];

        programs.java = {
          enable = true;
          package = pkgs.jdk21;
        };
      };
    };

  flake.modules.darwin.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      user = config.system.primaryUser;
      jetbrainsEnabled = config.home-manager.users.${user}.dendritic.apps.jetbrains.enable or false;
    in
    lib.mkIf jetbrainsEnabled {
      dendritic.dock.apps = lib.mkOrder 150 [
        "${pkgs.jetbrains-toolbox}/Applications/JetBrains Toolbox.app"
      ];
    };
}
