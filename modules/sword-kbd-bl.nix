# Sword 15 keyboard backlight: HID userspace tool.
# Never enables msi-ec kbd LED / EC writes (see hosts/nixos/sliceanddice patch).
{
  flake.modules.nixos.dendritic =
    {
      pkgs,
      lib,
      config,
      ...
    }:
    let
      cfg = config.dendritic.swordKbdBl;
      swordKbdBl = pkgs.callPackage ./pkgs/_dendritic-sword-kbd-bl.nix { };
    in
    {
      options.dendritic.swordKbdBl = {
        enable = lib.mkEnableOption "Sword 15 keyboard backlight HID tool";
      };

      config = lib.mkIf cfg.enable {
        environment.systemPackages = [ swordKbdBl ];

        # uaccess for classic MSIKLM + SteelSeries MSI factory / KLC PIDs.
        services.udev.extraRules = ''
          # MSIKLM region RGB (prior art)
          KERNEL=="hidraw*", ATTRS{idVendor}=="1770", ATTRS{idProduct}=="ff00", MODE="0660", TAG+="uaccess"
          # SteelSeries VID — factory 20xx + KLC (narrower TAG; tool probes PIDs)
          KERNEL=="hidraw*", ATTRS{idVendor}=="1038", MODE="0660", TAG+="uaccess"
        '';
      };
    };
}
