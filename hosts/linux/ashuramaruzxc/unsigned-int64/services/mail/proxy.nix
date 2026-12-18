{
  config,
  lib,
  pkgs,
  ...
}:
let
  publicMailDomain = "mail.tenjin-dk.com";
  bulwarkDomain = "mail.tenjin.com";
  stalwartAdminDomain = "stalwart.tenjin.com";
  mtaStsMeanrinDomain = "mta-sts.meanrin.cat";
  mtaStsTenjinDomain = "mta-sts.tenjin-dk.com";
  stalwartHttpUpstream = "http://127.0.0.1:8085";
  bulwarkUpstream = "http://127.0.0.1:${toString config.services.bulwark.port}";

  stalwartAdminOAuthClientJson = lib.strings.toJSON {
    client_id = "https://${stalwartAdminDomain}/admin/oauth-client.json";
    client_name = "Stalwart Web Interface";
    client_uri = "https://stalw.art";
    logo_uri = "https://${stalwartAdminDomain}/admin/logo.svg";
    redirect_uris = [ "https://${stalwartAdminDomain}/admin/oauth/callback" ];
    post_logout_redirect_uris = [ "https://${stalwartAdminDomain}/admin/login" ];
    token_endpoint_auth_method = "none";
    grant_types = [
      "authorization_code"
      "refresh_token"
    ];
    response_types = [ "code" ];
  };

  vpnAccessControl = ''
    allow 127.0.0.1;
    allow ::1;
    deny 172.16.31.1;
    allow 172.16.31.0/28;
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
  sops.secrets."acme/ovh_env" = {
    mode = "0640";
    owner = config.users.users.acme.name;
    group = config.users.users.acme.group;
  };

  security.acme.certs.${mtaStsMeanrinDomain} = {
    dnsProvider = "ovh";
    environmentFile = config.sops.secrets."acme/ovh_env".path;
  };

  services.nginx = {
    additionalModules = [ pkgs.nginxModules.moreheaders ];

    commonHttpConfig = ''
      map $http_origin $stalwart_cors_origin {
          default "";
          "https://${bulwarkDomain}" $http_origin;
          "https://${stalwartAdminDomain}" $http_origin;
      }
      map $http_origin $stalwart_cors_credentials {
          default "";
          "https://${bulwarkDomain}" "true";
          "https://${stalwartAdminDomain}" "true";
      }
    '';

    virtualHosts = {
      ${publicMailDomain} = {
        enableACME = true;
        extraConfig = ''
          deny 172.16.31.128/25;
          client_max_body_size 100m;
        '';
        locations = {
          # Restrict public /admin to VPN; use stalwart.tenjin.com over WireGuard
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

              set $cors_preflight "$request_method:$stalwart_cors_credentials";
              if ($cors_preflight = "OPTIONS:true") {
                  more_set_headers "Access-Control-Allow-Origin: $stalwart_cors_origin";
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

      ${stalwartAdminDomain} = privateTenjinTls // {
        extraConfig = ''
          client_max_body_size 100m;
          ${vpnAccessControl}
        '';
        locations = {
          # Override STALWART_PUBLIC_URL OAuth client metadata for the VPN origin
          "= /admin/oauth-client.json".extraConfig = ''
            default_type application/json;
            return 200 '${stalwartAdminOAuthClientJson}';
          '';
          # Request full admin OAuth scopes for the VPN-origin client
          "^~ /admin" = {
            proxyPass = stalwartHttpUpstream;
            proxyWebsockets = true;
            extraConfig = ''
              ${jmapProxyConfig}
              proxy_set_header Accept-Encoding "";
              sub_filter '<meta name="oauth-scopes" content="" />' '<meta name="oauth-scopes" content="openid offline_access urn:stalwart:oauth:scope:full" />';
              sub_filter_once on;
            '';
          };
          "/" = {
            proxyPass = stalwartHttpUpstream;
            proxyWebsockets = true;
            extraConfig = jmapProxyConfig;
          };
        };
      };

      ${mtaStsMeanrinDomain} = {
        enableACME = true;
        locations = {
          "= /.well-known/mta-sts.txt".proxyPass = stalwartHttpUpstream;
          "/".return = "404";
        };
      };

      ${mtaStsTenjinDomain} = {
        enableACME = true;
        locations = {
          "= /.well-known/mta-sts.txt".proxyPass = stalwartHttpUpstream;
          "/".return = "404";
        };
      };
    };
  };

  # Resolve private mail vhosts to the WireGuard IP inside the tenjin.com zone
  services.unbound.settings.server.local-data = [
    ''"${bulwarkDomain}. 10800 IN A 172.16.31.1"''
    ''"${stalwartAdminDomain}. 10800 IN A 172.16.31.1"''
  ];
}
