_: {
  services.jellyfin = {
    enable = true;
    user = "jellyfin";
    group = "jellyfin";
    openFirewall = false;
  };
  users.groups.jellyfin.members = [
    "ashuramaru"
    "transmission"
  ];
  users.users.jellyfin.extraGroups = [
    "ashuramaru"
    "transmission"
  ];
  services.nginx.virtualHosts = {
    "media.tenjin.com" = {
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      extraConfig = ''
        deny 172.16.31.1;
        allow 172.16.31.0/28;
        allow 172.16.31.128/25;
        deny all;
      '';
      locations."/" = {
        proxyPass = "http://127.0.0.1:8096";
        proxyWebsockets = true;
      };
    };
    "media.tenjin-dk.com" = {
      enableACME = true;
      locations."/" = {
        proxyPass = "http://127.0.0.1:8096";
        proxyWebsockets = true;
      };
    };
  };
}
