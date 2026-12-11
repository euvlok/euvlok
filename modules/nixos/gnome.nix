{
  pkgs,
  lib,
  config,
  ...
}:
let
  catppuccinGtk = pkgs.catppuccin-gtk-fausto.override {
    accent = config.catppuccin.accent;
    flavor = config.catppuccin.flavor;
    size = "compact";
    rimless = true;
  };
in
{

  options.euvlok.nixos.gnome.enable = lib.options.mkEnableOption "GNOME";

  config = lib.modules.mkIf config.euvlok.nixos.gnome.enable {
    euvlok.nixos.gui.enable = lib.modules.mkDefault true;

    programs.kdeconnect = {
      enable = true;
      package = lib.modules.mkIf (!config.euvlok.nixos.plasma.enable) pkgs.gnomeExtensions.gsconnect;
    };

    services = {
      displayManager.gdm.enable = true;
      desktopManager.gnome.enable = true;
      gnome.core-developer-tools.enable = true;
    };

    environment = {
      systemPackages =
        lib.attrsets.attrValues {
          inherit (pkgs)
            apostrophe # Markdown Editor
            gnome-obfuscate # Censor Private Info
            mousai # Shazam-like
            resources # Task Manager
            textpieces
            ;
          inherit (pkgs.gnomeExtensions) appindicator clipboard-indicator;
        }
        ++ lib.lists.optional config.catppuccin.enable catppuccinGtk;

      gnome.excludePackages = lib.attrsets.attrValues {
        inherit (pkgs)
          epiphany # Browser
          evince # Docs
          geary # Email
          gnome-console
          gnome-music
          gnome-tour
          ;
      };
    };
  };
}
