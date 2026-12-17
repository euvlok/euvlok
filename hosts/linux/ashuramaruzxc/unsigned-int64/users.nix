{
  pkgs,
  config,
  ...
}:
{
  programs.zsh.enable = true;
  sops.secrets."users/ashuramaru_password".neededForUsers = true;
  users.mutableUsers = false;
  users.groups = {
    ashuramaru.gid = config.users.users.ashuramaru.uid;
    password = {
      gid = config.users.users.password.uid;
      members = [
        "ashuramaru"
        "nextcloud"
      ];
    };
  };
  users.users = {
    password = {
      isSystemUser = true;
      group = "password";
      extraGroups = [ "ashuramaru" ];
    };
    root = {
      initialHashedPassword = "";
      openssh.authorizedKeys.keys = config.users.users.ashuramaru.openssh.authorizedKeys.keys;
      shell = pkgs.zsh;
    };
    ashuramaru = {
      isNormalUser = true;
      uid = 1000;
      home = "/Users/ashuramaru";
      description = "Mariè Levjéwa";
      hashedPasswordFile = config.sops.secrets."users/ashuramaru_password".path;
      extraGroups = [
        "ashuramaru"
        "wheel"
      ];
      openssh.authorizedKeys.keys = import ../../../keys/ashuramaru.nix;
      shell = pkgs.zsh;
    };
  };
}
