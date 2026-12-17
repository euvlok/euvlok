{ config, ... }:
{
  sops.secrets."mail/smtp_password" = {
    mode = "0640";
    owner = config.users.users.mail.name;
    group = config.users.users.mail.group;
  };
  users.groups.mail = {
    gid = config.users.users.mail.uid;
    members = [
      "nextcloud"
      "vaultwarden"
      "grafana"
      "forgejo"
    ];
  };
  users.users.mail = {
    uid = 4322;
    isSystemUser = true;
    group = "mail";
    extraGroups = [
      "nextcloud"
      "vaultwarden"
      "grafana"
    ];
  };
  programs.msmtp = {
    enable = true;
    accounts = {
      default = {
        auth = true;
        tls = true;
        tls_starttls = false;
        port = 465;
        host = "mail.tenjin-dk.com";
        from = "no-reply@cloud.tenjin-dk.com";
        user = "no-reply@cloud.tenjin-dk.com";
        passwordeval = "cat ${toString config.sops.secrets."mail/smtp_password".path}";
      };
    };
  };
}
