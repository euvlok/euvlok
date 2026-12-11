{ pkgs, ... }:
{
  packages = [ pkgs.kdePackages.kdeconnect-kde ];
  systemd.services.kdeconnect = {
    description = "KDE Connect daemon";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.kdePackages.kdeconnect-kde}/bin/kdeconnectd";
      Restart = "on-abort";
    };
  };
}
