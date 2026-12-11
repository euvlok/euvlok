{ euvlokInputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.catppuccin;
  source = euvlokInputs.catppuccin;
  sources = (import source { inherit pkgs; }).packages;
  locks = lib.importJSON (source + /pkgs/sources.json);
  # These sources are read at evaluation time, not built by a derivation
  tree =
    repo:
    fetchTree {
      type = "github";
      owner = "catppuccin";
      inherit repo;
      inherit (locks.${repo}) rev;
      narHash = locks.${repo}.hash;
    };
  flavor = lib.types.enum [
    "latte"
    "frappe"
    "macchiato"
    "mocha"
  ];
in
{
  key = toString ./options.nix;
  options.catppuccin = {
    enable = lib.mkEnableOption "Catppuccin";
    autoEnable = lib.mkOption {
      type = lib.types.bool;
      default = cfg.enable;
    };
    flavor = lib.mkOption {
      type = flavor;
      default = "mocha";
    };
    accent = lib.mkOption {
      type = lib.types.enum [
        "rosewater"
        "flamingo"
        "pink"
        "mauve"
        "red"
        "maroon"
        "peach"
        "yellow"
        "green"
        "teal"
        "sky"
        "sapphire"
        "blue"
        "lavender"
      ];
      default = "mauve";
    };
    sources = lib.mkOption {
      type = lib.types.lazyAttrsOf lib.types.raw;
      default = { };
      apply =
        overrides:
        sources
        // {
          palette = tree "palette";
          starship = "${tree "starship"}/themes";
          gitui = "${tree "gitui"}/themes";
        }
        // overrides;
    };
    chromium = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = cfg.autoEnable;
      };
      flavor = lib.mkOption {
        type = flavor;
        default = cfg.flavor;
      };
    };
  };
}
