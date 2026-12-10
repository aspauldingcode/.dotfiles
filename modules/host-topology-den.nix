{
  inputs,
  ...
}:
let
  # Wrap nix-darwin/nixos system builders so they pass `specialArgs.inputs`.
  withInputs =
    builder: args:
    builder (
      args
      // {
        specialArgs = (args.specialArgs or { }) // {
          inherit inputs;
        };
      }
    );
  darwinSystemWithInputs = withInputs inputs.nix-darwin.lib.darwinSystem;
  nixosSystemWithInputs = withInputs inputs.nixpkgs.lib.nixosSystem;
in
{
  imports = [ inputs.den.flakeModule ];

  # Only mba (macOS) and sliceanddice (NixOS).
  den.hosts.aarch64-darwin.mba = {
    instantiate = darwinSystemWithInputs;
  };

  den.hosts.x86_64-linux.sliceanddice = {
    instantiate = nixosSystemWithInputs;
  };

  den.aspects.mba = {
    darwin = {
      imports = [
        { nixpkgs.config.allowUnsupportedSystem = true; }
        ../hosts/darwin/mba
      ];
    };
  };

  den.aspects.sliceanddice = {
    nixos = {
      imports = [ ../hosts/nixos/sliceanddice ];
    };
  };
}
