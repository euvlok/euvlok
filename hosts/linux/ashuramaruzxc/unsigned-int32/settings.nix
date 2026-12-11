{ config, ... }:
{
  systemd.tmpfiles.settings.desktop."/etc/.Trash-${toString config.users.users.ashuramaru.uid}".d = {
    mode = "0700";
    user = "ashuramaru";
    group = "users";
  };

  services.gvfs.enable = true;

  # Limine caps boot entries but leaves the profile generations rooted
  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 30d";
  };

  nix.settings.trusted-users = [
    "@wheel"
    "ashuramaru"
  ];
}
