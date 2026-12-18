{
  lib,
  config,
  pkgs,
  ...
}:
let
  commonrrsetting = {
    auth = {
      method = "Forms";
      required = "DisabledForLocalAddresses";
      trustcgnatipaddresses = true;
    };
    server.trustednetworks = "172.16.31.1/32";
  };
  # Restrict private torrent and *arr vhosts to remote VPN peers only (no
  # localhost or local WireGuard IP) so compromised local workers cannot pivot
  # through nginx into unauthenticated Transmission or *arr endpoints
  privateVhostAcl = ''
    deny 172.16.31.1;
    allow 172.16.31.0/28;
    deny all;
  '';
in
{
  sops.secrets."transmission/env" = {
    mode = "0640";
    owner = config.users.users.transmission.name;
    group = config.users.users.transmission.group;
  };
  services.transmission = {
    enable = true;
    openPeerPorts = false;
    downloadDirPermissions = "775";
    home = "/var/lib/transmission/public";
    settings = {
      # kB/s: 25000 kB/s = 25 MB/s
      speed-limit-up-enabled = true;
      speed-limit-up = 25000;
      speed-limit-down-enabled = true;
      speed-limit-down = 25000;
      alt-speed-up = 25000;
      alt-speed-down = 25000;
      utp-enabled = true;
      watch-dir-enabled = true;
      watch-dir = "${config.services.transmission.home}/watch-dir";
      incomplete-dir-enabled = true;
      incomplete-dir = "${config.services.transmission.home}/incomplete";
      download-dir = "${config.services.transmission.home}/Downloads";
      rpc-bind-address = "172.16.31.1";
      rpc-port = 18765;
      rpc-whitelist-enabled = true;
      rpc-whitelist = "172.16.31.*";
      rpc-host-whitelist-enabled = true;
      rpc-host-whitelist = "public.tenjin.com,172.16.31.1,localhost";
      dht-enabled = false;
      pex-enabled = false;
      lpd-enabled = false;
    };
    webHome = pkgs.flood-for-transmission;
  };
  systemd.services.transmission = {
    after = [ "wg-quick-wireguard0.service" ];
    wants = [ "wg-quick-wireguard0.service" ];
  };

  # The public peer port is deliberately exposed only on the WAN interface
  networking.firewall.interfaces.${config.networking.nat.externalInterface} = {
    allowedTCPPorts = [ 51413 ];
    allowedUDPPorts = [ 51413 ];
  };
  services.radarr = {
    enable = true;
    user = "jellyfin";
    group = "jellyfin";
  };
  services.sonarr = {
    enable = true;
    user = "jellyfin";
    group = "jellyfin";
    settings = commonrrsetting;
  };
  services.lidarr = {
    enable = true;
    user = "jellyfin";
    group = "jellyfin";
    settings = commonrrsetting;
  };
  services.readarr = {
    enable = true;
    user = "jellyfin";
    group = "jellyfin";
    settings = commonrrsetting;
  };
  services.bazarr = {
    enable = true;
    user = "jellyfin";
    group = "jellyfin";
    settings = commonrrsetting // {
      general.port = 8763;
    };
  };
  services.prowlarr.enable = true;
  services.unbound.settings.server.local-data = [
    ''"lib.tenjin.com. 10800 IN A 172.16.31.1"''
  ];
  users.groups.transmission = {
    gid = 70;
    members = [
      "jellyfin"
      "transmission"
    ];
  };
  users.users.transmission = {
    homeMode = "0770";
    openssh.authorizedKeys.keys = config.users.users.ashuramaru.openssh.authorizedKeys.keys;
    group = "${config.users.groups.transmission.name}";
    extraGroups = [
      "jellyfin"
      "transmission"
    ];
    uid = 70;
    shell = pkgs.zsh;
  };
  services.nginx.virtualHosts = {
    "public.tenjin.com" = {
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      extraConfig = privateVhostAcl;
      locations."/" = {
        proxyPass = "http://172.16.31.1:18765";
      };
    };
    "private.tenjin.com" = {
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      extraConfig = privateVhostAcl;
      locations."/" = {
        proxyPass = "http://172.16.31.1:9091";
      };
    };
    "lib.tenjin.com" = {
      sslCertificate = "/etc/ssl/self/tenjin.com/tenjin.com.crt";
      sslCertificateKey = "/etc/ssl/self/tenjin.com/tenjin.com.key";
      sslTrustedCertificate = "/etc/ssl/self/tenjin.com/ca.crt";
      extraConfig = privateVhostAcl;
      locations."/radarr" = {
        proxyPass = "http://172.16.31.1:7878/radarr";
      };
      locations."/radarr/api" = {
        proxyPass = "http://172.16.31.1:7878";
      };
      locations."/lidarr" = {
        proxyPass = "http://172.16.31.1:8686/lidarr";
      };
      locations."/lidarr/api" = {
        proxyPass = "http://172.16.31.1:8686";
      };
      locations."/readarr" = {
        proxyPass = "http://172.16.31.1:8787/readarr";
      };
      locations."/readarr/api" = {
        proxyPass = "http://172.16.31.1:8787";
      };
      locations."/bazarr" = {
        proxyPass = "http://172.16.31.1:8763/bazarr";
      };
      locations."/bazarr/api" = {
        proxyPass = "http://172.16.31.1:8763";
      };
      locations."/sonarr" = {
        proxyPass = "http://172.16.31.1:8989/sonarr";
      };
      locations."/sonarr/api" = {
        proxyPass = "http://172.16.31.1:8989";
      };
      locations."/prowlarr" = {
        proxyPass = "http://172.16.31.1:9696/prowlarr";
      };
      locations."/prowlarr/api" = {
        proxyPass = "http://172.16.31.1:9696";
      };
    };
  };
  virtualisation.oci-containers.containers."transmission_private" = {
    image = "haugene/transmission-openvpn";
    environmentFiles = [ "${config.sops.secrets."transmission/env".path}" ];
    environment = {
      "OPENVPN_PROVIDER" = "custom";
      "OPENVPN_CONFIG" = "airvpn";
      "DISABLE_PORT_UPDATER" = "true";
      "TRANSMISSION_PEER_PORT" = "11623";
      "TRANSMISSION_PEER_PORT_RANDOM_ON_START" = "false";
      "TRANSMISSION_PORT_FORWARDING_ENABLED" = "false";
      "DROP_DEFAULT_ROUTE" = "true";
      "LOCAL_NETWORK" = "172.16.31.0/24";

      "TRANSMISSION_WEB_UI" = "flood-for-transmission";
      "TRANSMISSION_RPC_PORT" = "9091";
      "TRANSMISSION_RPC_USERNAME" = "ashuramaru";
      "TRANSMISSION_DOWNLOAD_DIR" = "/data/Downloads";
      "TRANSMISSION_INCOMPLETE_DIR_ENABLED" = "true";
      "TRANSMISSION_INCOMPLETE_DIR" = "/data/incomplete";

      "TRANSMISSION_SPEED_LIMIT_UP_ENABLED" = "true";
      "TRANSMISSION_SPEED_LIMIT_UP" = "15000";
      "TRANSMISSION_SPEED_LIMIT_DOWN_ENABLED" = "true";
      "TRANSMISSION_SPEED_LIMIT_DOWN" = "15000";
      "TRANSMISSION_ALT_SPEED_UP" = "15000";
      "TRANSMISSION_ALT_SPEED_DOWN" = "15000";

      "TZ" = "Europe/Berlin";
      "PUID" = "70";
      "PGID" = "70";
    };
    volumes = [
      "/var/lib/transmission/private:/data:rw"
      "/var/lib/transmission/private/config:/config:rw"
      "/var/lib/transmission/private/airvpn:/etc/openvpn/custom"
    ];
    ports = [ "172.16.31.1:9091:9091/tcp" ];
    log-driver = "journald";
    devices = [ "/dev/net/tun" ];
    capabilities = {
      NET_BIND_SERVICE = false;
      NET_ADMIN = true;
      MKNOD = true;
    };
    networks = [ "transmission_openvpn-default" ];
    extraOptions = [
      "--security-opt=no-new-privileges"
      "--network-alias=transmission-ovpn"
    ];
  };
  systemd.services."podman-transmission_private" = {
    serviceConfig = {
      Restart = lib.modules.mkOverride 500 "always";
      # Recreate the isolated network if podman-auto-prune removed it while stopped
      ExecStartPre = lib.modules.mkAfter [
        (pkgs.writeShellScript "ensure-transmission-openvpn-network" ''
          ${lib.meta.getExe' pkgs.podman "podman"} network inspect transmission_openvpn-default >/dev/null 2>&1 \
            || ${lib.meta.getExe' pkgs.podman "podman"} network create transmission_openvpn-default --opt isolate=true
        '')
      ];
    };
    after = [ "podman-network-transmission_openvpn-default.service" ];
    requires = [ "podman-network-transmission_openvpn-default.service" ];
    partOf = [ "podman-compose-transmission_openvpn-root.target" ];
    wantedBy = [ "podman-compose-transmission_openvpn-root.target" ];
  };
  systemd.services."podman-network-transmission_openvpn-default" = {
    path = [ pkgs.podman ];
    serviceConfig = {
      Type = "oneshot";
    };
    script = ''
      podman network inspect transmission_openvpn-default || podman network create transmission_openvpn-default --opt isolate=true
    '';
    partOf = [ "podman-compose-transmission_openvpn-root.target" ];
    wantedBy = [ "podman-compose-transmission_openvpn-root.target" ];
  };
  systemd.targets."podman-compose-transmission_openvpn-root" = {
    unitConfig = {
      Description = "Root target generated by compose2nix.";
    };
    wantedBy = [ "multi-user.target" ];
  };
}
