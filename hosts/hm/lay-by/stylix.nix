{
  config,
  lib,
  pkgs,
  ...
}:
{
  stylix = {
    autoEnable = true;
    targets.hyprlock.enable = false;
    targets.spicetify.enable = true;
    targets.zen-browser = {
      enable = true;
      profileNames = [ "default" ];
    };
    targets.rofi.enable = false;
    # The pinned Stylix still configures Wayprompt, which Home Manager removed
    targets.wayprompt.enable = false;
    # targets.anki.enable = false;
    # targets.hyprpaper.enable = false;
  };

  home.pointerCursor.enable = true;

  gtk = {
    enable = true;
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme;
    };
    cursorTheme = {
      name = "Breeze-Dark";
      package = pkgs.kdePackages.breeze-gtk;
    };
    gtk4.theme = lib.modules.mkDefault config.gtk.theme;
  };
}
