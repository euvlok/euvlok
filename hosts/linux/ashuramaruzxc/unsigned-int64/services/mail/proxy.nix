{
  config,
  pkgs,
  ...
}:
let
  publicMailDomain = "mail.tenjin-dk.com";
  bulwarkDomain = "mail.tenjin.com";
  stalwartHttpUpstream = "http://127.0.0.1:8085";
  bulwarkUpstream = "http://127.0.0.1:${toString config.services.bulwark.port}";

  vpnAccessControl = ''
    allow 127.0.0.1;
    allow ::1;
    allow 172.16.31.0/24;
    allow 100.64.0.0/10;
    allow fd7a:115c:a1e0::/48;
    deny all;
  '';

  privateTenjinTls = {
    sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
    sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
    sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
  };

  jmapProxyConfig = ''
    # Keep JMAP EventSource streams unbuffered
    proxy_buffering off;
    proxy_read_timeout 86400s;
    proxy_send_timeout 86400s;
  '';
in
{
  services.nginx = {
    additionalModules = [ pkgs.nginxModules.moreheaders ];

    commonHttpConfig = ''
      map $http_origin $stalwart_cors_origin {
          default "";
          "https://${bulwarkDomain}" $http_origin;
      }
      map $http_origin $stalwart_cors_credentials {
          default "";
          "https://${bulwarkDomain}" "true";
      }
    '';

    virtualHosts = {
      ${publicMailDomain} = {
        enableACME = true;
        extraConfig = "client_max_body_size 100m;";
        locations = {
          # Admin UI stays VPN-only via Unbound split-DNS
          "^~ /admin" = {
            proxyPass = stalwartHttpUpstream;
            proxyWebsockets = true;
            extraConfig = ''
              ${vpnAccessControl}
              ${jmapProxyConfig}
            '';
          };
          "/" = {
            proxyPass = stalwartHttpUpstream;
            proxyWebsockets = true;
            extraConfig = ''
              ${jmapProxyConfig}

              set $cors_preflight "$request_method:$stalwart_cors_origin";
              if ($cors_preflight = "OPTIONS:https://${bulwarkDomain}") {
                  more_set_headers "Access-Control-Allow-Origin: https://${bulwarkDomain}";
                  more_set_headers "Access-Control-Allow-Credentials: true";
                  more_set_headers "Access-Control-Allow-Methods: GET, POST, PUT, PATCH, DELETE, OPTIONS, PROPFIND, PROPPATCH, MKCOL, COPY, MOVE, REPORT";
                  more_set_headers "Access-Control-Allow-Headers: Authorization, Content-Type, Accept, Origin, X-Requested-With, Depth, If-Match, If-None-Match";
                  more_set_headers "Access-Control-Max-Age: 86400";
                  more_set_headers "Vary: Origin";
                  return 204;
              }

              proxy_hide_header Access-Control-Allow-Origin;
              proxy_hide_header Access-Control-Allow-Credentials;
              proxy_hide_header Access-Control-Allow-Methods;
              proxy_hide_header Access-Control-Allow-Headers;
              proxy_hide_header Access-Control-Expose-Headers;
              more_set_headers "Access-Control-Allow-Origin: $stalwart_cors_origin";
              more_set_headers "Access-Control-Allow-Credentials: $stalwart_cors_credentials";
              more_set_headers "Vary: Origin";
            '';
          };
        };
      };

      ${bulwarkDomain} = privateTenjinTls // {
        extraConfig = ''
          client_max_body_size 100m;
          ${vpnAccessControl}
        '';
        locations."/" = {
          proxyPass = bulwarkUpstream;
          proxyWebsockets = true;
          extraConfig = jmapProxyConfig;
        };
      };
    };
  };

  # Static single-host zone prevents VPN clients falling back to public AAAA
  services.unbound.settings.server = {
    local-zone = [
      ''"${publicMailDomain}." static''
    ];
    local-data = [
      ''"${bulwarkDomain}. 10800 IN A 172.16.31.1"''
      ''"${publicMailDomain}. 10800 IN A 172.16.31.1"''
      ''"${publicMailDomain}. 10800 IN HTTPS 1 . alpn=h3,h2"''
    ];
  };
}
