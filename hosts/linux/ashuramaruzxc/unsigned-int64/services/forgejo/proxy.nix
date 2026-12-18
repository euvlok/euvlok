{ config, lib, ... }:
let
  cfg = config.services.forgejo;
  privateDomain = "git.tenjin.com";
  proxyLocations = {
    "/" = {
      proxyPass = cfg.settings.server.LOCAL_ROOT_URL;
      proxyWebsockets = true;
      extraConfig = ''
        proxy_request_buffering off;
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
      '';
    };
    # Forgejo serves uploaded avatars before its normal sign-in middleware
    "~ ^/(avatars|repo-avatars)/" = {
      proxyPass = lib.strings.removeSuffix "/" cfg.settings.server.LOCAL_ROOT_URL;
      extraConfig = ''
        auth_request /_forgejo_auth;
        # headers-more preserves the inherited security headers
        more_set_headers "Cache-Control: private, no-store";
      '';
    };
    "= /_forgejo_auth" = {
      proxyPass = "${cfg.settings.server.LOCAL_ROOT_URL}user/settings";
      extraConfig = ''
        internal;
        proxy_method GET;
        proxy_pass_request_body off;
        proxy_set_header Content-Length "";
        proxy_intercept_errors on;
        error_page 301 302 303 307 308 = @forgejo_login_required;
      '';
    };
    "@forgejo_login_required".return = "403";
    # --- Admin ACL (deny isolated guests) ---
    "^~ /admin" = {
      proxyPass = lib.strings.removeSuffix "/" cfg.settings.server.LOCAL_ROOT_URL;
      proxyWebsockets = true;
      extraConfig = ''
        deny 172.16.31.128/25;
        proxy_request_buffering off;
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
      '';
    };
    # These endpoints are exclusively for the local Prometheus and runner
    "= /metrics".return = "404";
    "^~ /metrics/".return = "404";
    "^~ /api/actions/".return = "404";
    "^~ /api/internal/".return = "404";
  };
in
{
  services.nginx.virtualHosts = {
    ${cfg.settings.server.DOMAIN} = {
      enableACME = true;
      # Stream large Git/LFS uploads; Forgejo performs authentication itself
      extraConfig = "client_max_body_size 0;";
      locations = proxyLocations;
    };
    ${privateDomain} = {
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      # Private DNS alone does not stop requests with a forged Host/SNI name
      extraConfig = ''
        client_max_body_size 0;
        allow 127.0.0.1;
        allow ::1;
        deny 172.16.31.1;
        allow 172.16.31.0/28;
        allow 172.16.31.128/25;
        deny all;
      '';
      locations = proxyLocations;
    };
  };
  services.unbound.settings.server.local-data = [
    ''"${privateDomain}. 10800 IN A 172.16.31.1"''
  ];
}
