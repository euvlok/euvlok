{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Single source of truth for Cloudflare proxy ranges used by both Nextcloud's
  # trusted_proxies and the nginx origin allowlist (https://www.cloudflare.com/ips/)
  cloudflareCidrs = [
    "173.245.48.0/20"
    "103.21.244.0/22"
    "103.22.200.0/22"
    "103.31.4.0/22"
    "141.101.64.0/18"
    "108.162.192.0/18"
    "190.93.240.0/20"
    "188.114.96.0/20"
    "197.234.240.0/22"
    "198.41.128.0/17"
    "162.158.0.0/15"
    "104.16.0.0/13"
    "104.24.0.0/14"
    "172.64.0.0/13"
    "131.0.72.0/22"
    "2400:cb00::/32"
    "2606:4700::/32"
    "2803:f800::/32"
    "2405:b500::/32"
    "2405:8100::/32"
    "2a06:98c0::/29"
    "2c0f:f248::/32"
  ];

  nextcloudOriginCidrs = [
    "127.0.0.1/32"
    "::1/128"
    "172.16.31.0/28"
    "172.16.31.128/25"
  ]
  ++ cloudflareCidrs;
in
{
  services.nextcloud = {
    enable = true;
    enableImagemagick = true;
    database.createLocally = true;
    package = pkgs.nextcloud35;
    cli.memoryLimit = "1G";
    poolSettings = {
      "listen.mode" = "0600";
      "pm" = "dynamic";
      "pm.max_children" = "120";
      "pm.start_servers" = "12";
      "pm.min_spare_servers" = "6";
      "pm.max_spare_servers" = "18";
      "pm.max_requests" = "500";
    };

    extraApps = {
      inherit (config.services.nextcloud.package.packages.apps)
        # admin
        user_oidc
        notify_push
        twofactor_webauthn
        # ical
        calendar
        contacts
        deck
        # productivity
        mail
        polls
        forms
        tasks
        spreed
        qownnotesapi
        richdocuments
        previewgenerator
        # misc
        groupfolders
        gpoddersync
        bookmarks
        cookbook
        music
        ;
      # Camera raw previes
      # camerarawpreviews = pkgs.fetchNextcloudApp {
      #   appName = "camerarawpreviews";
      #   homepage = "https://redirect.github.com/ariselseng/camerarawpreviews";
      #   description = "Camera Raw Previews app for Nextcloud";
      #   url = "https://github.com/ariselseng/camerarawpreviews/releases/download/v0.8.7/camerarawpreviews_nextcloud.tar.gz";
      #   sha256 = "sha256-aiMUSJQVbr3xlJkqOaE3cNhdZu3CnPEIWTNVOoG4HSo=";
      #   license = "${lib.licenses.agpl3Only.shortName}";
      #   appVersion = "0.8.7";
      # };
    };
    extraAppsEnable = true;
    hostName = "cloud.tenjin-dk.com";
    https = true;
    caching = {
      redis = true;
      apcu = false;
    };
    # DAV uploads are chunked at 64 MiB for Cloudflare Pro (up to 500 GiB total),
    # so PHP workers do not need a 500 GiB per-request upload or memory limit
    maxUploadSize = "512M";
    config.dbtype = "pgsql";
    settings = {
      enable_previews = true;
      enabledPreviewProviders = [
        "OC\\Preview\\PNG"
        "OC\\Preview\\JPEG"
        "OC\\Preview\\GIF"
        "OC\\Preview\\BMP"
        "OC\\Preview\\XBitmap"
        "OC\\Preview\\MP3"
        "OC\\Preview\\TXT"
        "OC\\Preview\\MarkDown"
        "OC\\Preview\\OpenDocument"
        "OC\\Preview\\Krita"
        "OC\\Preview\\HEIC"
        "OC\\Preview\\WebP"
        "OC\\Preview\\SVG"
        "OC\\Preview\\TIFF"
        "OC\\Preview\\PDF"
        "OC\\Preview\\Movie"
        "OC\\Preview\\Font"
      ];
      overwriteprotocol = "https";
      # 64 MiB per request fits Cloudflare Pro and allows 500 GiB within 10,000 DAV chunks
      "files.chunked_upload.max_size" = 64 * 1024 * 1024;
      forwarded_for_headers = [ "HTTP_CF_CONNECTING_IP" ];
      trusted_proxies = cloudflareCidrs;
      default_phone_region = "UA";
      maintenance_window_start = 1;
      metadata_max_filesize = 256;
      redis = {
        host = "/run/redis-nextcloud/redis.sock";
        port = 0;
      };
      mail_smtpmode = "sendmail";
      mail_sendmailmode = "pipe";
      "memcache.local" = "\\OC\\Memcache\\Redis";
      "memcache.distributed" = "\\OC\\Memcache\\Redis";
      "memcache.locking" = "\\OC\\Memcache\\Redis";
    };
    phpOptions = {
      "opcache.memory_consumption" = "256";
      "opcache.interned_strings_buffer" = "32";
      "opcache.max_accelerated_files" = "20000";
      "opcache.jit" = "disable";
      "opcache.jit_buffer_size" = "0";
      "max_file_uploads" = "20";
    };
    phpExtraExtensions = all: [
      all.pdlib
      all.smbclient
    ];
  };

  systemd.services = {
    nextcloud-setup = {
      after = [ "redis-nextcloud.service" ];
      requires = [ "redis-nextcloud.service" ];
    };
    phpfpm-nextcloud = {
      after = [ "redis-nextcloud.service" ];
      wants = [ "redis-nextcloud.service" ];
      serviceConfig = {
        DeviceAllow = "";
        ProtectSystem = lib.modules.mkForce "strict";
        ReadWritePaths = [
          config.services.nextcloud.home
          "${config.services.nextcloud.datadir}/data"
        ];
        SystemCallFilter = lib.modules.mkAfter [ "~@aio" ];
      };
    };
    nextcloud-cron.serviceConfig = {
      CapabilityBoundingSet = "";
      DeviceAllow = "";
      LockPersonality = true;
      NoNewPrivileges = true;
      PrivateDevices = true;
      PrivateTmp = true;
      ProcSubset = "pid";
      ProtectClock = true;
      ProtectControlGroups = true;
      ProtectHome = true;
      ProtectHostname = true;
      ProtectKernelLogs = true;
      ProtectKernelModules = true;
      ProtectKernelTunables = true;
      ProtectProc = "invisible";
      ProtectSystem = "strict";
      ReadWritePaths = [
        config.services.nextcloud.home
        "${config.services.nextcloud.datadir}/data"
      ];
      RestrictAddressFamilies = [
        "AF_UNIX"
        "AF_INET"
        "AF_INET6"
        "AF_NETLINK"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = [
        "@system-service"
        "~@privileged"
        "~@aio"
      ];
    };
  };

  services.redis.servers.nextcloud = {
    enable = true;
    port = 0;
    user = "nextcloud";
    unixSocketPerm = 600;
  };

  systemd.services.redis-nextcloud.serviceConfig.RuntimeDirectoryMode = lib.modules.mkForce "0700";

  # Evaluate origin allowlist against the raw peer address ($realip_remote_addr)
  # so direct-to-origin scans are blocked even if realip is added later
  services.nginx.commonHttpConfig = lib.modules.mkAfter ''
    geo $realip_remote_addr $nextcloud_origin_allowed {
      default 0;
      172.16.31.1/32 0;
      ${lib.strings.concatMapStringsSep "\n      " (cidr: "${cidr} 1;") nextcloudOriginCidrs}
    }
  '';

  services.nginx.virtualHosts = {
    "${config.services.nextcloud.hostName}" = {
      enableACME = true;
      extraConfig = lib.modules.mkBefore ''
        if ($nextcloud_origin_allowed = 0) {
          return 403;
        }
      '';
    };
  };
}
