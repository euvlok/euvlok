{
  lib,
  config,
  euvlokData,
  pkgs,
  ...
}:
let
  datasourceUid = "dnscrypt-prometheus";
in
{
  sops.secrets."monitoring/grafana_secret_key" = {
    mode = "0400";
    owner = config.users.users.grafana.name;
    group = config.users.users.grafana.group;
    restartUnits = [ "grafana.service" ];
  };
  sops.secrets."monitoring/grafana_pgsql" = {
    mode = "0640";
    owner = config.users.users.grafana.name;
    group = config.users.users.grafana.group;
  };
  services.grafana = {
    provision = {
      enable = true;
      datasources.settings.datasources = [
        {
          name = "DNSCrypt Prometheus";
          uid = datasourceUid;
          type = "prometheus";
          access = "proxy";
          url = "http://127.0.0.1:${toString config.services.prometheus.port}/prometheus";
          jsonData.timeInterval = "30s";
          editable = false;
        }
      ];
      dashboards.settings.providers = [
        {
          name = "dnscrypt-router";
          folder = "DNS";
          type = "file";
          # Preserve dashboard history when the Nix store path changes
          disableDeletion = true;
          options.path = "${euvlokData + "/grafana/dnscrypt"}";
        }
      ];
    };
    enable = true;
    settings = {
      server = {
        enable_gzip = true;
        enforce_domain = true;
        protocol = "http";
        domain = "metrics.tenjin.com";
        http_addr = "127.0.0.1";
        http_port = 2301;
        serve_from_sub_path = true;
        # root_url = "%(protocol)s://%(domain)s:%(http_port)s/";
        root_url = "https://metrics.tenjin.com/grafana/";
      };
      database = {
        type2 = "postgres";
        name = "grafana";
        user = "grafana";
        password = "$__file{${config.sops.secrets."monitoring/grafana_pgsql".path}}";
        ssl_mode = "disable";
        host = "127.0.0.1:5432";
        log_queries = true;
      };
      smtp = {
        enabled = true;
        host = "mail.tenjin-dk.com:465";
        user = "no-reply@cloud.tenjin-dk.com";
        password = "$__file{${config.sops.secrets."mail/smtp_password".path}}";
        from_address = "no-reply@cloud.tenjin-dk.com";
        from_name = "grafana notifyer";
        ehlo_identity = "metrics.tenjin-dk.com";
      };
      user = {
        verify_email_enabled = true;
        default_theme = true;
        default_language = "en_us";
      };
      security.secret_key = "$__file{${config.sops.secrets."monitoring/grafana_secret_key".path}}";
    };
    declarativePlugins = lib.attrsets.attrValues {
      # These datasource plugins are distributed separately in Grafana 13
      inherit (pkgs.grafanaPlugins)
        grafana-piechart-panel
        prometheus
        loki
        ;
    };
  };
  # Include the private Tenjin CA in Grafana's trust bundle
  systemd.services.grafana = {
    environment.SSL_CERT_FILE = "/run/grafana/ca-certificates.crt";
    serviceConfig.LoadCredential = [ "tenjin-ca:/etc/ssl/self/tenjin.com/ca.crt" ];
    preStart = ''
      ${lib.meta.getExe' pkgs.coreutils "cat"} ${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt \
        "$CREDENTIALS_DIRECTORY/tenjin-ca" > "$RUNTIME_DIRECTORY/ca-certificates.crt"
    '';
  };
  systemd.services.prometheus = {
    after = [
      "nginx.service"
      "unbound.service"
    ];
    requires = [
      "nginx.service"
      "unbound.service"
    ];
  };
  systemd.services.loki = {
    after = [
      "nginx.service"
      "unbound.service"
    ];
    requires = [
      "nginx.service"
      "unbound.service"
    ];
  };
  services.prometheus = {
    enable = true;
    # Keep enough history for the EcoFlow dashboard's 30-day energy query
    retentionTime = "35d";
    listenAddress = "127.0.0.1";
    webExternalUrl = "/prometheus";
    port = 9000;
    exporters = {
      node = {
        enable = true;
        listenAddress = "127.0.0.1";
        enabledCollectors = [
          "systemd"
          "logind"
          "mountstats"
          "ethtool"
          "sysctl"
        ];
        port = 9100;
      };
      wireguard = {
        enable = true;
        listenAddress = "127.0.0.1";
        withRemoteIp = true;
        singleSubnetPerField = true;
        port = 9101;
      };
      redis = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = 9102;
      };
    };
    scrapeConfigs = [
      # Router metrics use WireGuard with source 172.16.31.1.
      {
        job_name = "dnscrypt-router";
        scheme = "http";
        metrics_path = "/metrics";
        scrape_interval = "30s";
        scrape_timeout = "10s";
        static_configs = [
          {
            targets = [ "172.16.31.2:8080" ];
            labels = {
              device = "rt-be88u";
            };
          }
        ];
      }
      {
        job_name = "unsigned-int64";
        static_configs = [
          { targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.node.port}" ]; }
        ];
      }
      {
        job_name = "wireguard";
        static_configs = [
          { targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.wireguard.port}" ]; }
        ];
      }
      {
        job_name = "redis";
        static_configs = [
          { targets = [ "127.0.0.1:${toString config.services.prometheus.exporters.redis.port}" ]; }
        ];
      }
      {
        job_name = "grafana";
        metrics_path = "/grafana/metrics";
        static_configs = [
          { targets = [ "127.0.0.1:${toString config.services.grafana.settings.server.http_port}" ]; }
        ];
      }
      {
        job_name = "prometheus";
        metrics_path = "/prometheus/metrics";
        static_configs = [ { targets = [ "127.0.0.1:${toString config.services.prometheus.port}" ]; } ];
      }
      {
        job_name = "ecoflow";
        metrics_path = "/metrics";
        scrape_interval = "30s";
        static_configs = [
          { targets = [ "127.0.0.1:${config.services.ecolinker.environment.PROMETHEUS_PORT}" ]; }
        ];
      }
    ];
  };
  services.loki = {
    enable = true;
    configuration = {
      server = {
        http_listen_address = "127.0.0.1";
        http_listen_port = 3100;
        grpc_listen_address = "127.0.0.1";
      };
      auth_enabled = false;

      ingester = {
        lifecycler = {
          address = "127.0.0.1";
          ring = {
            kvstore = {
              store = "inmemory";
            };
            replication_factor = 1;
          };
        };
        chunk_idle_period = "1h";
        max_chunk_age = "1h";
        chunk_target_size = 999999;
        chunk_retain_period = "30s";
      };

      schema_config = {
        configs = [
          {
            from = "2023-12-31";
            object_store = "filesystem";
            store = "tsdb";
            schema = "v13";
            index = {
              prefix = "loki_ops_index_";
              period = "24h";
            };
          }
        ];
      };

      storage_config = {
        boltdb_shipper = {
          active_index_directory = "/var/lib/loki/boltdb-shipper-active";
          cache_location = "/var/lib/loki/boltdb-shipper-cache";
          cache_ttl = "24h";
        };
        tsdb_shipper = {
          active_index_directory = "/var/lib/loki/tsdb-index";
          cache_location = "/var/lib/loki/tsdb-cache";
        };
        filesystem = {
          directory = "/var/lib/loki/chunks";
        };
      };

      limits_config = {
        reject_old_samples = true;
        reject_old_samples_max_age = "168h";
      };

      table_manager = {
        retention_deletes_enabled = false;
        retention_period = "0s";
      };

      compactor = {
        working_directory = "/var/lib/loki";
        compactor_ring = {
          kvstore = {
            store = "inmemory";
          };
        };
      };
    };
  };
  services.fluent-bit = {
    enable = true;
    settings.pipeline = {
      inputs = [
        {
          name = "systemd";
          tag = "systemd.*";
          db = "/var/lib/fluent-bit/systemd.db";
          read_from_tail = true;
        }
      ];
      outputs = [
        {
          name = "loki";
          match = "systemd.*";
          host = "127.0.0.1";
          port = config.services.loki.configuration.server.http_listen_port;
          labels = "job=systemd-journal,host=unsigned-int64,unit=$_SYSTEMD_UNIT";
          retry_limit = 10;
        }
      ];
    };
  };
  # Let systemd give the dynamic service user a persistent journal cursor
  systemd.services.fluent-bit.serviceConfig.StateDirectory = "fluent-bit";

  services.nginx.virtualHosts = {
    "${config.services.grafana.settings.server.domain}" = {
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      # Keep 127.0.0.1/::1 allowed for tenjin-tls-renewal health checks
      extraConfig = ''
        allow 127.0.0.1;
        allow ::1;
        deny 172.16.31.1;
        allow 172.16.31.0/28;
        deny all;
      '';
      locations = {
        "/grafana/" = {
          proxyPass = "http://${toString config.services.grafana.settings.server.http_addr}:${toString config.services.grafana.settings.server.http_port}";
          proxyWebsockets = true;
        };
        "/grafana/api/live/" = {
          proxyPass = "http://${toString config.services.grafana.settings.server.http_addr}:${toString config.services.grafana.settings.server.http_port}";
          proxyWebsockets = true;
        };
        "/prometheus" = {
          proxyPass = "http://127.0.0.1:${toString config.services.prometheus.port}";
          proxyWebsockets = true;
        };
      };
    };
  };
}
