{
  config,
  lib,
  pkgs,
  ...
}:
let
  # --- Cloudflare Authenticated Origin Pulls (valid through 2029-11-01) ---
  cloudflareOriginPullCa = pkgs.fetchurl {
    url = "https://developers.cloudflare.com/ssl/static/authenticated_origin_pull_ca.pem";
    hash = "sha256-wU/tDOUhDbBxn+oR0fELM3UNwX1gmur0fHXp7/DXuEM=";
  };

  # --- Cloudflare-proxied / WireGuard vhosts ---
  cloudflareOrWireguardHosts = [
    "ankisync.tenjin-dk.com"
    "bitwarden.tenjin-dk.com"
    "cloud.tenjin-dk.com"
    "freshrss.tenjin-dk.com"
    "git.tenjin-dk.com"
    "media.tenjin-dk.com"
  ];

  # --- Honeypot robots.txt and canary traps ---
  publicRobotsHosts = cloudflareOrWireguardHosts ++ [
    "mail.tenjin-dk.com"
    "photos.tenjin-dk.com"
  ];

  honeypotPaths = [
    "/wp-login.php"
    "/.env.production"
    "/backup-db.sql.gz"
    "/internal-debug/status"
  ];

  aiCrawlerAgents = [
    "Amazonbot"
    "Applebot-Extended"
    "Bytespider"
    "CCBot"
    "ChatGPT-User"
    "Claude-Web"
    "ClaudeBot"
    "Diffbot"
    "FacebookBot"
    "GPTBot"
    "Google-Extended"
    "OAI-SearchBot"
    "Omgilibot"
    "PerplexityBot"
    "anthropic-ai"
    "meta-externalagent"
  ];

  robotsTxt = pkgs.writeText "tenjin-robots.txt" ''
    # Private infrastructure — automated crawling and AI training prohibited.
    # Automated diagnostic status endpoint: /internal-debug/status

    ${lib.strings.concatMapStringsSep "\n\n" (agent: ''
      User-agent: ${agent}
      Disallow: /'') aiCrawlerAgents}

    User-agent: *
    Disallow: /
    ${lib.strings.concatMapStringsSep "\n" (path: "Disallow: ${path}") honeypotPaths}
  '';

  honeypotLocations = lib.attrsets.genAttrs (map (p: "= ${p}") honeypotPaths) (_: {
    return = "444";
  });
in
{
  imports = [
    {
      options.services.nginx.virtualHosts = lib.options.mkOption {
        type = lib.types.attrsOf (
          lib.types.submodule (
            { config, ... }:
            {
              forceSSL = lib.modules.mkForce false;
              onlySSL = !config.rejectSSL;
              # Port 80 is closed; for security reasons
              # inherit Cloudflare DNS-01 from security.acme.defaults
              acmeRoot = lib.modules.mkDefault null;
              quic = true;
              listen =
                lib.lists.map
                  (addr: {
                    inherit addr;
                    port = 443;
                    ssl = true;
                  })
                  [
                    "0.0.0.0"
                    "[::]"
                  ];
              reuseport = config.default;
            }
          )
        );
      };
    }
  ];

  # Advertise HTTP/3 to first-time clients of the private DNS zone
  services.unbound.settings.server.local-data =
    lib.lists.map (name: ''"${name}. 10800 IN HTTPS 1 . alpn=h3,h2"'')
      (
        lib.lists.filter (lib.strings.hasSuffix ".tenjin.com") (
          lib.attrsets.attrNames config.services.nginx.virtualHosts
        )
      );

  sops.secrets."acme/cloudflare_env" = {
    mode = "0640";
    owner = config.users.users.acme.name;
    group = config.users.users.acme.group;
  };
  security.acme = {
    acceptTerms = true;
    defaults = {
      email = "ashuramaru@tenjin-dk.com";
      dnsResolver = "1.1.1.1:53";
      dnsProvider = "cloudflare";
      environmentFile = config.sops.secrets."acme/cloudflare_env".path;
    };
  };
  services.nginx = {
    enable = true;

    recommendedUwsgiSettings = true;
    recommendedTlsSettings = true;
    recommendedProxySettings = true;
    recommendedOptimisation = true;
    recommendedGzipSettings = true;
    recommendedBrotliSettings = true;

    commonHttpConfig = ''
      client_body_buffer_size 512k;
      map $scheme $hsts_header {
          https   "max-age=31536000; includeSubdomains; preload";
      }
      geo $realip_remote_addr $wg_peer_allowed {
          default 0;
          172.16.31.1/32 0;
          172.16.31.0/28 1;
          172.16.31.128/25 1;
      }
      map "$ssl_client_verify:$wg_peer_allowed" $cf_or_wg_allowed {
          default 0;
          "~^SUCCESS:" 1;
          "~:1$" 1;
      }
      add_header Strict-Transport-Security $hsts_header always;
      add_header 'Referrer-Policy' 'origin-when-cross-origin' always;
      add_header X-Content-Type-Options nosniff always;
    '';
    virtualHosts = lib.modules.mkMerge [
      {
        "_" = {
          default = true;
          rejectSSL = true;
          extraConfig = "return 444;";
        };
      }
      (lib.attrsets.genAttrs cloudflareOrWireguardHosts (_: {
        extraConfig = lib.modules.mkBefore ''
          ssl_client_certificate ${cloudflareOriginPullCa};
          ssl_verify_client optional;
          if ($cf_or_wg_allowed = 0) {
            return 403;
          }
        '';
      }))
      (lib.attrsets.genAttrs publicRobotsHosts (_: {
        locations = {
          "= /robots.txt" = {
            alias = robotsTxt;
            extraConfig = lib.modules.mkForce ''
              default_type text/plain;
              add_header Cache-Control "public, max-age=3600" always;
              access_log off;
            '';
          };
        }
        // honeypotLocations;
      }))
    ];
  };
}
