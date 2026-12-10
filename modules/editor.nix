{
  # Posit Edit is the primary terminal IDE; Neovim/NixVim are not managed here.
  flake.modules.homeManager.dendritic =
    { pkgs, lib, ... }:
    let
      isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
      # Local checkout — rebuild after PositEdit changes:
      #   nix flake lock --update-input posit-edit && nh darwin switch …
      positEdit = pkgs.posit-edit;
    in
    {
      home.packages =
        with pkgs;
        [
          positEdit
          uv
          treefmt
        ]
        ++ lib.optionals isDarwin [
          sourcekit-lsp
        ];

      home.sessionVariables = {
        EDITOR = "posit-edit";
        VISUAL = "posit-edit";
      };

      programs.zsh.shellAliases = {
        vi = "posit-edit";
        vim = "posit-edit";
        nvim = "posit-edit";
        e = "posit-edit";
        pe = "posit-edit";
        pst = "pst";
      };
    };
}
