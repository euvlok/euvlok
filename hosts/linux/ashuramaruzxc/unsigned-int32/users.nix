{ pkgs, config, ... }:
{
  sops.secrets."users/ashuramaru_password".neededForUsers = true;
  users = {
    mutableUsers = false;
    groups = {
      ashuramaru = {
        gid = config.users.users.ashuramaru.uid;
        members = [ "${config.users.users.ashuramaru.name}" ];
      };
    };
    users = {
      root = {
        initialHashedPassword = "";
        shell = pkgs.zsh;
      };
      ashuramaru = {
        isNormalUser = true;
        description = "Mariè Levjéwa";
        home = "/Users/ashuramaru";
        uid = 1000;
        hashedPasswordFile = config.sops.secrets."users/ashuramaru_password".path;
        extraGroups = [
          "wheel"
          "networkmanager"
          "camera"
          "video"
          "audio"
          "storage"
        ];
        openssh.authorizedKeys.keys = import ../../../keys/ashuramaru.nix;
        shell = pkgs.zsh;
      };
    };
  };
}
