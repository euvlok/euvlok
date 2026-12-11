{ lib, osConfig, ... }:
{
  systemd.services.kdeconnect = {
    description = "KDE Connect daemon";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = lib.meta.getExe' osConfig.programs.kdeconnect.package "kdeconnectd";
      Restart = "on-abort";
    };
  };
}
