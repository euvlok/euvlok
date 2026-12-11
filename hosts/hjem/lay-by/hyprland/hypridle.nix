{
  config,
  lib,
  ...
}:
{
  systemd.services.hypridle = {
    description = "Hypridle";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    unitConfig.ConditionEnvironment = "WAYLAND_DISPLAY";
    restartTriggers = [ config.xdg.config.files."hypr/hypridle.conf".source ];
    serviceConfig = {
      ExecStart = lib.meta.getExe config.rum.programs.hypridle.package;
      Restart = "always";
      RestartSec = 10;
    };
  };
  rum.programs.hypridle = {
    enable = true;
    settings = {
      general = {
        after_sleep_cmd = "hyprctl dispatch dpms on";
        ignore_dbus_inhibit = false;
        lock_cmd = "hyprlock";
      };
      listener = [
        {
          timeout = 900;
          on-timeout = "hyprlock";
        }
        {
          timeout = 1200;
          on-timeout = "hyprctl dispatch dpms off";
          on-resume = "hyprctl dispatch dpms on";
        }
      ];
    };
  };
}
