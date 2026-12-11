{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  dunst = config.rum.programs.dunst.package;
  colors = osConfig.lib.stylix.colors.withHashtag;
  inherit (osConfig.stylix) fonts opacity;
  alpha = lib.toHexString (builtins.floor (opacity.popups * 255 + 0.5));
  urgency = frame: {
    background = colors.base01 + alpha;
    foreground = colors.base05;
    frame_color = frame;
    highlight = frame;
  };
  iconPaths = lib.cartesianProduct {
    prefix = [
      "/run/current-system/sw"
      "/etc/profiles/per-user/${config.user}"
      pkgs.papirus-icon-theme
      pkgs.hicolor-icon-theme
    ];
    theme = [
      "Papirus-Dark"
      "hicolor"
    ];
    category = [
      "actions"
      "animations"
      "apps"
      "categories"
      "devices"
      "emblems"
      "emotes"
      "filesystem"
      "intl"
      "legacy"
      "mimetypes"
      "places"
      "status"
      "stock"
    ];
  };
in
{
  rum.programs.dunst.enable = true;
  xdg.data.files."dbus-1/services/org.knopwob.dunst.service".source =
    "${dunst}/share/dbus-1/services/org.knopwob.dunst.service";
  rum.programs.dunst.settings =
    lib.attrsets.mapAttrsRecursive
      (_: value: if builtins.isString value then builtins.toJSON value else value)
      {
        global = {
          width = 300;
          height = 150;
          origin = "bottom-right";
          offset = "10x10";
          transparency = 70;
          frame_width = 1;
          corner_radius = 5;
          font = "${fonts.sansSerif.name} ${toString fonts.sizes.popups}";
          separator_color = colors.base02;
          icon_path = lib.concatMapStringsSep ":" (
            {
              prefix,
              theme,
              category,
            }:
            "${prefix}/share/icons/${theme}/32x32/${category}"
          ) iconPaths;
        };
        urgency_low = urgency colors.base03;
        urgency_normal = urgency colors.base0D;
        urgency_critical = urgency colors.base08;
      };
  systemd.services.dunst = {
    description = "Dunst notification daemon";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    reloadTriggers = [ config.xdg.config.files."dunst/dunstrc".source ];
    serviceConfig = {
      Type = "dbus";
      BusName = "org.freedesktop.Notifications";
      ExecStart = lib.meta.getExe dunst;
      ExecReload = "${lib.meta.getExe' dunst "dunstctl"} reload";
    };
  };
}
