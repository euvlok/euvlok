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
  fetchSource = import ../../../lib/catppuccin.nix {
    inherit lib;
    inherit (euvlokInputs) catppuccin;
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
          palette = fetchSource "palette";
          starship = "${fetchSource "starship"}/themes";
          gitui = "${fetchSource "gitui"}/themes";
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
