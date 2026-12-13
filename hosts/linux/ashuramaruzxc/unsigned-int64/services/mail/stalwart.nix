{
  config,
  lib,
  pkgs,
  ...
}:
let
  package = pkgs.stalwart_1;
  dataDir = "/var/lib/stalwart";
  httpPort = 8085;
  jsonFormat = pkgs.formats.json { };

  configFile = jsonFormat.generate "stalwart-config.json" {
    "@type" = "PostgreSql";
    host = "127.0.0.1";
    port = 5432;
    database = "stalwart";
    authUsername = "stalwart";
    useTls = false;
  };
in
{
  environment.systemPackages = [
    package
    pkgs.stalwart-cli
  ];

  users.groups.stalwart = { };
  users.users.stalwart = {
    isSystemUser = true;
    group = "stalwart";
    # Read nginx-owned ACME certs
    extraGroups = [ config.services.nginx.group ];
  };

  security.acme.certs."mail.tenjin-dk.com" = {
    extraLegoRenewFlags = [ "--reuse-key" ];
    reloadServices = [ "stalwart.service" ];
  };

  services.postgresql = {
    ensureDatabases = [ "stalwart" ];
    ensureUsers = [
      {
        name = "stalwart";
        ensureDBOwnership = true;
      }
    ];
  };
  services.postgresqlBackup.databases = [ "stalwart" ];

  systemd.tmpfiles.rules = [
    "d '${dataDir}' 0750 stalwart stalwart - -"
    "d '${dataDir}/blobs' 0750 stalwart stalwart - -"
  ];

  # services.stalwart in Nixpkgs is still pinned to 0.15 (config.toml)
  systemd.services.stalwart = {
    description = "Stalwart Mail and Collaboration Server";
    wantedBy = [ "multi-user.target" ];
    after = [
      "local-fs.target"
      "network-online.target"
      "postgresql.service"
      "unbound.service"
    ];
    requires = [ "postgresql.service" ];
    wants = [
      "network-online.target"
      "unbound.service"
    ];

    environment = {
      # Publish https:// in OAuth/JMAP discovery behind nginx
      STALWART_PUBLIC_URL = "https://mail.tenjin-dk.com";
      # Avoid Vaultwarden on 8080
      STALWART_RECOVERY_MODE_BIND = "127.0.0.1";
      STALWART_RECOVERY_MODE_PORT = toString httpPort;
    };

    serviceConfig = {
      Type = "notify";
      LimitNOFILE = 65536;
      KillMode = "process";
      KillSignal = "SIGINT";
      Restart = "on-failure";
      RestartSec = 5;
      SyslogIdentifier = "stalwart";

      ExecStart = "${lib.meta.getExe package} --config=${configFile}";

      User = "stalwart";
      Group = "stalwart";
      StateDirectory = "stalwart";
      CacheDirectory = "stalwart";
      ReadWritePaths = [ dataDir ];

      AmbientCapabilities = [ "CAP_NET_BIND_SERVICE" ];
      CapabilityBoundingSet = [ "CAP_NET_BIND_SERVICE" ];

      DeviceAllow = [ "" ];
      LockPersonality = true;
      MemoryDenyWriteExecute = true;
      PrivateDevices = true;
      PrivateTmp = true;
      PrivateUsers = false; # incompatible with CAP_NET_BIND_SERVICE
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
      RestrictAddressFamilies = [
        "AF_INET"
        "AF_INET6"
        "AF_UNIX"
      ];
      RestrictNamespaces = true;
      RestrictRealtime = true;
      RestrictSUIDSGID = true;
      SystemCallArchitectures = "native";
      SystemCallFilter = [
        "@system-service"
        "~@privileged"
      ];
      UMask = "0077";
    };
  };

  # Allow inbound SMTP (STARTTLS), SMTPS, and IMAPS
  networking.firewall.allowedTCPPorts = [
    25
    465
    993
  ];
}
