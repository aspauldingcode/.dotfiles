# Static Base16 fallback when Stylix / dendritic-appearance are absent.
# Not auto-imported (underscore prefix); `import` from app modules as needed.
{ lib }:
let
  hexDigits = {
    "0" = 0;
    "1" = 1;
    "2" = 2;
    "3" = 3;
    "4" = 4;
    "5" = 5;
    "6" = 6;
    "7" = 7;
    "8" = 8;
    "9" = 9;
    "a" = 10;
    "b" = 11;
    "c" = 12;
    "d" = 13;
    "e" = 14;
    "f" = 15;
  };
  hexToDec =
    hex: lib.foldl' (acc: ch: acc * 16 + hexDigits.${lib.toLower ch}) 0 (lib.stringToCharacters hex);
  enrich =
    name: value:
    let
      r = hexToDec (builtins.substring 0 2 value);
      g = hexToDec (builtins.substring 2 2 value);
      b = hexToDec (builtins.substring 4 2 value);
    in
    {
      ${name} = value;
      "${name}-rgb-r" = toString r;
      "${name}-rgb-g" = toString g;
      "${name}-rgb-b" = toString b;
    };
  base = {
    base00 = "1a1b26";
    base01 = "1f2335";
    base02 = "292e42";
    base03 = "565f89";
    base04 = "737aa2";
    base05 = "a9b1d6";
    base06 = "c0caf5";
    base07 = "c0caf5";
    base08 = "f7768e";
    base09 = "ff9e64";
    base0A = "e0af68";
    base0B = "9ece6a";
    base0C = "89dceb";
    base0D = "7aa2f7";
    base0E = "bb9af7";
    base0F = "565f89";
  };
  colors = lib.foldl' (acc: n: acc // enrich n base.${n}) { } (lib.attrNames base);
in
{
  inherit colors;
  withHashtag = lib.mapAttrs (_: v: "#${v}") base;
  fonts = {
    monospace = {
      name = "JetBrains Mono";
    };
    sansSerif = {
      name = "Inter";
    };
    sizes = {
      terminal = 14;
      applications = 14;
      desktop = 12;
    };
  };
}
