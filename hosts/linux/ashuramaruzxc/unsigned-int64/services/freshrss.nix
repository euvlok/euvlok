{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Trim PHP 8.5 to only the extensions FreshRSS actually uses so unused C
  # extensions (mysqlnd, soap, ldap, ftp, pcntl, pdo_odbc) are never loaded
  freshrssPhp = pkgs.php.withExtensions (
    { all, ... }:
    [
      all.ctype
      all.curl
      all.dom
      all.fileinfo
      all.filter
      all.iconv
      all.intl
      all.mbstring
      all.openssl
      all.pdo
      all.pdo_pgsql
      all.session
      all.zip
      all.zlib
    ]
  );

  # Block private, WireGuard, CGNAT (RFC 6598), and link-local egress from
  # FreshRSS workers. Keep localhost reachable for Unbound DNS on 127.0.0.1/::1
  privateIpDeny = [
    "link-local"
    "10.0.0.0/8"
    "172.16.0.0/12"
    "192.168.0.0/16"
    "100.64.0.0/10"
    "fc00::/7"
  ];
in
{
  sops.secrets."freshrss/admin_password" = {
    mode = "0400";
    owner = config.users.users.freshrss.name;
    group = config.users.users.freshrss.group;
  };

  services.freshrss = {
    enable = true;
    package = pkgs.freshrss.override { php = freshrssPhp; };
    virtualHost = "freshrss.tenjin-dk.com";
    baseUrl = "https://freshrss.tenjin-dk.com";
    webserver = "nginx";
    defaultUser = "admin";
    passwordFile = config.sops.secrets."freshrss/admin_password".path;
    database = {
      type = "pgsql";
      host = "/run/postgresql";
    };
  };

  services.phpfpm.pools.freshrss = {
    phpPackage = freshrssPhp;
    settings = {
      "pm.max_children" = lib.modules.mkForce 10;
      "request_terminate_timeout" = "300s";
    };
    phpOptions = {
      "allow_url_fopen" = "Off";
      "allow_url_include" = "Off";
      "cgi.fix_pathinfo" = 0;
      "disable_functions" = "exec,passthru,shell_exec,system,proc_open,popen,pcntl_exec,dl";
      "expose_php" = "Off";
      "opcache.jit" = "disable";
      "opcache.jit_buffer_size" = 0;
      "session.cookie_httponly" = 1;
      "session.cookie_samesite" = "Lax";
      "session.cookie_secure" = 1;
      "session.use_strict_mode" = 1;
    };
  };

  systemd.services = {
    freshrss-config = {
      after = [ "postgresql.target" ];
      requires = [ "postgresql.target" ];
    };
    freshrss-updater = {
      after = [ "postgresql.target" ];
      wants = [ "postgresql.target" ];
      serviceConfig.IPAddressDeny = privateIpDeny;
    };
    phpfpm-freshrss = {
      after = [
        "postgresql.target"
        "freshrss-config.service"
      ];
      wants = [ "postgresql.target" ];
      serviceConfig = {
        DeviceAllow = "";
        IPAddressDeny = privateIpDeny;
        ProtectSystem = lib.modules.mkForce "strict";
        ReadWritePaths = [ config.services.freshrss.dataDir ];
        SystemCallFilter = lib.modules.mkAfter [ "~@aio" ];
      };
    };
  };

  services.nginx.virtualHosts = {
    "freshrss.tenjin-dk.com" = {
      enableACME = true;
      locations."~ ^.+?\\.php(/.*)?$" = {
        tryFiles = "$fastcgi_script_name =404";
        extraConfig = lib.modules.mkAfter ''
          fastcgi_param HTTP_PROXY "";
          fastcgi_param HTTP_X_FORWARDED_PROTO $scheme;
          fastcgi_param HTTP_X_FORWARDED_HOST $host;
          fastcgi_param HTTP_X_FORWARDED_PREFIX "";
        '';
      };
    };
    "freshrss.tenjin.com" = {
      root = "${config.services.freshrss.package}/p";
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      extraConfig = ''
        deny 172.16.31.1;
        allow 172.16.31.0/28;
        allow 172.16.31.128/25;
        deny all;
      '';
      locations = {
        "/" = {
          tryFiles = "$uri $uri/ index.php";
          index = "index.php index.html index.htm";
        };
        "~ ^.+?\\.php(/.*)?$" = {
          tryFiles = "$fastcgi_script_name =404";
          extraConfig = ''
            fastcgi_pass unix:${config.services.phpfpm.pools.${config.services.freshrss.pool}.socket};
            fastcgi_split_path_info ^(.+\.php)(/.*)$;
            set $path_info $fastcgi_path_info;
            fastcgi_param PATH_INFO $path_info;
            include ${pkgs.nginx}/conf/fastcgi_params;
            include ${pkgs.nginx}/conf/fastcgi.conf;
            fastcgi_param HTTP_PROXY "";
            fastcgi_param HTTP_X_FORWARDED_PROTO $scheme;
            fastcgi_param HTTP_X_FORWARDED_HOST $host;
            fastcgi_param HTTP_X_FORWARDED_PREFIX "";
          '';
        };
      };
    };
  };

  services.unbound.settings.server.local-data = [
    ''"freshrss.tenjin.com. 10800 IN A 172.16.31.1"''
  ];
}
