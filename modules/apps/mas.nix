# Mac App Store — native nix-darwin `programs.mas` (since 26.11).
#
# Hosts set:
#   programs.mas.enable = true;
#   programs.mas.packages = { Xcode = 497799835; … };
#
# Package pin: overlays.nix may still pull a newer `pkgs.mas` from unstable.
{ ... }:
{
}
