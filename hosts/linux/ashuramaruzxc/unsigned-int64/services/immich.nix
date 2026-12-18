{ lib, ... }:
{
  services.immich = {
    enable = true;
    host = "127.0.0.1";
    port = 2283;
    openFirewall = false;

    mediaLocation = "/mnt/media/immich";
    accelerationDevices = [
      "/dev/dri/renderD128"
      "/dev/kfd"
    ];

    database = {
      enable = true;
      createDB = true;
    };
    redis.enable = true;

    environment = {
      CPU_CORES = "16";
      IMMICH_TRUSTED_PROXIES = "127.0.0.1,::1";
      LIBVA_DRIVER_NAME = "radeonsi";
      TZ = "Europe/Berlin";
    };

    machine-learning.environment = {
      MIOPEN_USER_DB_PATH = "/var/cache/immich/miopen/db";
      MIOPEN_CUSTOM_CACHE_DIR = "/var/cache/immich/miopen/kernels";

      # One worker avoids loading a second copy of every model into memory
      MACHINE_LEARNING_WORKERS = "1";
      MACHINE_LEARNING_REQUEST_THREADS = "8";
      MACHINE_LEARNING_MODEL_INTER_OP_THREADS = "1";
      MACHINE_LEARNING_MODEL_INTRA_OP_THREADS = "4";
      MACHINE_LEARNING_MODEL_TTL = "1800";
      MACHINE_LEARNING_WORKER_TIMEOUT = lib.modules.mkForce "300";
    };

    settings = {
      newVersionCheck.enabled = false;
      server.externalDomain = "https://photos.tenjin-dk.com";

      ffmpeg = {
        accel = "vaapi";
        accelDecode = true;
        preferredHwDevice = "/dev/dri/renderD128";
        preset = "slow";
        targetResolution = "1080";
        targetVideoCodec = "h264";
        transcode = "required";
      };

      # Higher-throughput queues sized for 16 Zen 4 cores. CPU-heavy queues
      # stay below the core count, and VA-API conversion remains conservative
      job = {
        backgroundTask.concurrency = 8;
        faceDetection.concurrency = 4;
        library.concurrency = 8;
        metadataExtraction.concurrency = 12;
        migration.concurrency = 8;
        notifications.concurrency = 8;
        ocr.concurrency = 2;
        search.concurrency = 8;
        sidecar.concurrency = 8;
        smartSearch.concurrency = 4;
        thumbnailGeneration.concurrency = 12;
        videoConversion.concurrency = 2;
      };
    };
  };

  # Immich uses Redis for its BullMQ job queues. Keep it private on a Unix
  # socket, preserve queued work across restarts, and never evict queue keys
  services.redis = {
    vmOverCommit = true;
    servers.immich = {
      port = 0;
      openFirewall = false;
      unixSocket = "/run/redis-immich/redis.sock";
      unixSocketPerm = 660;

      databases = 1;
      maxclients = 1024;
      appendOnly = true;
      appendFsync = "everysec";
      save = [
        [
          3600
          1
        ]
        [
          300
          100
        ]
      ];

      settings = {
        maxmemory-policy = "noeviction";
        aof-use-rdb-preamble = true;
        lazyfree-lazy-eviction = true;
        lazyfree-lazy-expire = true;
        lazyfree-lazy-server-del = true;
      };
    };
  };

  users.users.immich.extraGroups = [
    "render"
    "video"
  ];

  systemd.tmpfiles.rules = [
    "d /mnt/media/immich 0700 immich immich -"
  ];
  systemd.services.immich-server.unitConfig.RequiresMountsFor = "/mnt/media/immich";

  services.nginx.virtualHosts."photos.tenjin-dk.com" = {
    enableACME = true;
    # --- WireGuard + owner IP ACL (DNS-only vhost) ---
    extraConfig = ''
      allow 127.0.0.1;
      allow ::1;
      deny 172.16.31.1;
      allow 172.16.31.0/28;
      allow 172.16.31.128/25;
      allow 213.111.120.55;
      deny all;
    '';

    locations = {
      # --- Admin ACL (owner only) ---
      "^~ /admin" = {
        proxyPass = "http://127.0.0.1:2283";
        proxyWebsockets = true;
        extraConfig = ''
          allow 127.0.0.1;
          allow ::1;
          deny 172.16.31.1;
          allow 172.16.31.0/28;
          allow 213.111.120.55;
          deny all;
        '';
      };
      "/" = {
        proxyPass = "http://127.0.0.1:2283";
        proxyWebsockets = true;

        extraConfig = ''
          client_max_body_size 50000M;
          client_body_buffer_size 1024k;
          proxy_request_buffering off;
          proxy_read_timeout 600s;
          proxy_send_timeout 600s;
          send_timeout 600s;
        '';
      };
    };
  };
}
