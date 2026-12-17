{
  config,
  pkgs,
  ...
}:
let
  privateDomain = "bitwarden.tenjin.com";
  # Allow only remote VPN peers (no localhost or local WireGuard IP) so
  # compromised local workers cannot reach Vaultwarden /admin
  vpnOnlyAcl = ''
    deny 172.16.31.1;
    allow 172.16.31.0/24;
    deny all;
  '';
  proxyHeaders = ''
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_hide_header X-Frame-Options;
  '';
in
{
  sops.secrets."vaultwarden/env" = {
    mode = "0400";
    owner = config.users.users.vaultwarden.name;
    group = config.users.users.vaultwarden.group;
  };

  services.vaultwarden = {
    enable = true;
    package = pkgs.vaultwarden-postgresql;
    environmentFile = config.sops.secrets."vaultwarden/env".path;
    dbBackend = "postgresql";
    config = {
      domain = "https://bitwarden.tenjin-dk.com";
      rocketAddress = "127.0.0.1";
      rocketPort = "8080";
      rocketLog = "critical";

      websocketEnabled = true;
      websocketAddress = "127.0.0.1";
      websocketPort = "3012";
      enableDbWal = true;

      signupsAllowed = false;
      signupsVerify = true;
      signupsDomainsWhitelist = "tenjin-dk.com, meanrin.cat";

      smtpHost = "mail.tenjin-dk.com";
      smtpSecurity = "force_tls";
      smtpPort = 465;
      smtpAuthMechanism = "Login";
      smtpUsername = "no-reply@cloud.tenjin-dk.com";
      smtpFrom = "no-reply@cloud.tenjin-dk.com";
      smtpFromName = "Admin of bitwarden.tenjin-dk.com";
    };
  };
  services.nginx.upstreams."vaultwarden-default" = {
    extraConfig = ''
      keepalive 2;
    '';
    servers = {
      "127.0.0.1:8080" = {
        backup = false;
      };
    };
  };
  services.nginx.virtualHosts = {
    "bitwarden.tenjin-dk.com" = {
      serverName = "bitwarden.tenjin-dk.com";
      enableACME = true;
      locations = {
        "/" = {
          proxyPass = "http://vaultwarden-default";
          proxyWebsockets = true;
          extraConfig = proxyHeaders;
        };
        # Restrict public /admin to VPN peers; use bitwarden.tenjin.com/admin
        # over WireGuard since bitwarden.tenjin-dk.com is Cloudflare-proxied
        "^~ /admin" = {
          proxyPass = "http://vaultwarden-default";
          proxyWebsockets = true;
          extraConfig = ''
            ${vpnOnlyAcl}
            ${proxyHeaders}
          '';
        };
      };
    };
    ${privateDomain} = {
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      extraConfig = vpnOnlyAcl;
      locations."/" = {
        proxyPass = "http://vaultwarden-default";
        proxyWebsockets = true;
        extraConfig = proxyHeaders;
      };
    };
  };
  services.unbound.settings.server.local-data = [
    ''"${privateDomain}. 10800 IN A 172.16.31.1"''
  ];
}
