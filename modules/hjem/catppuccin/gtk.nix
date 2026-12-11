{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.euvlok.catppuccinGtk;
  package = pkgs.callPackage ../../../packages/catppuccin/gtk.nix {
    inherit (cfg)
      accent
      flavor
      size
      rimless
      ;
  };
in
{
  options.euvlok.catppuccinGtk = {
    enable = lib.options.mkEnableOption "Catppuccin GTK theme by Fausto-Korpsvart";
    flavor = lib.options.mkOption {
      type = lib.types.enum [
        "latte"
        "frappe"
        "macchiato"
        "mocha"
      ];
      default = "mocha";
      description = "Catppuccin color palette used by the GTK theme.";
    };
    accent = lib.options.mkOption {
      type = lib.types.enum [
        "blue"
        "flamingo"
        "green"
        "lavender"
        "maroon"
        "mauve"
        "peach"
        "pink"
        "red"
        "rosewater"
        "sapphire"
        "sky"
        "teal"
        "yellow"
      ];
      default = "mauve";
      description = "Accent color used by the GTK theme.";
    };
    size = lib.options.mkOption {
      type = lib.types.enum [
        "standard"
        "compact"
      ];
      default = "standard";
      description = "Widget size of the GTK theme.";
    };
    rimless = lib.options.mkEnableOption "GTK windows and menus without border rims";
  };

  config.rum.misc.gtk = lib.mkIf cfg.enable {
    enable = lib.mkDefault true;
    packages = [ package ];
    settings.theme-name = package.themeName;
    css.gtk4 = ''@import url("file://${package}/share/themes/${package.themeName}/gtk-4.0/gtk.css");'';
  };
}
