{
  config,
  lib,
  pkgs,
  ...
}:
{
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_18;
    enableJIT = true;
    # Keep PostgreSQL bound to localhost only instead of wildcard *
    enableTCPIP = false;
    settings = {
      password_encryption = "scram-sha-256";
      max_worker_processes = 16;
      max_parallel_workers = 12;
      max_parallel_workers_per_gather = 4;
      max_parallel_maintenance_workers = 4;
    };

    ensureDatabases = [
      "vaultwarden"
      "grafana"
      "ecolinker"
      "freshrss"
    ];
    ensureUsers = [
      {
        # Revoke privileges on the unused legacy superuser role instead of
        # leaving a passwordless superuser account in pg_authid
        name = "superuser";
        ensureClauses = {
          login = false;
          superuser = false;
          createrole = false;
          createdb = false;
        };
      }
      {
        name = "vaultwarden";
        ensureDBOwnership = true;
      }
      {
        name = "grafana";
        ensureDBOwnership = true;
      }
      {
        name = "ecolinker";
        ensureDBOwnership = true;
      }
      {
        name = "freshrss";
        ensureDBOwnership = true;
      }
    ];
    authentication = lib.modules.mkForce ''
      #type database    DBuser      origin-address auth-method
      local all         postgres                   peer
      local all         superuser                  reject
      host  all         postgres    0.0.0.0/0      reject
      host  all         postgres    ::/0           reject
      host  all         superuser   0.0.0.0/0      reject
      host  all         superuser   ::/0           reject

      # Unix-socket services: strict 1:1 OS peer identity, zero TCP access
      ${lib.strings.optionalString config.services.forgejo.enable ''
        local forgejo   forgejo                    peer
        local forgejo   all                        reject
        host  forgejo   all         0.0.0.0/0      reject
        host  forgejo   all         ::/0           reject
        local all       forgejo                    reject
        host  all       forgejo     0.0.0.0/0      reject
        host  all       forgejo     ::/0           reject
      ''}
      local nextcloud   nextcloud                  peer
      local freshrss    freshrss                   peer
      local immich      immich                     peer
      local ecolinker   ecolinker                  peer
      local vaultwarden vaultwarden                peer

      # Scoped loopback TCP rules. Stalwart currently connects over 127.0.0.1
      # without a password and Vaultwarden's DATABASE_URL lives in SOPS; switch
      # both lines to scram-sha-256 (or Unix socket peer) once their DB passwords
      # are verified in pg_authid.
      host  grafana     grafana     127.0.0.1/32   scram-sha-256
      host  grafana     grafana     ::1/128        scram-sha-256
      host  stalwart    stalwart    127.0.0.1/32   trust
      host  stalwart    stalwart    ::1/128        trust
      host  vaultwarden vaultwarden 127.0.0.1/32   trust
      host  vaultwarden vaultwarden ::1/128        trust

      # Deny everything else explicitly
      local all         all                        reject
      host  all         all         0.0.0.0/0      reject
      host  all         all         ::/0           reject
    '';
  };

  services.postgresqlBackup = {
    enable = true;
    databases = [
      "nextcloud"
      "freshrss"
      "vaultwarden"
      "grafana"
      "immich"
      "ecolinker"
    ];
    location = "/var/lib/backup/postgresql";
  };
}
