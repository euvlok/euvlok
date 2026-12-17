{
  pkgs,
  lib,
  config,
  ...
}:
let
  wanInterface = config.networking.nat.externalInterface;
  iptables = lib.meta.getExe' pkgs.iptables "iptables";
  ip6tables = lib.meta.getExe' pkgs.iptables "ip6tables";
in
{
  sops.secrets."wireguard/server" = { };
  sops.secrets."wireguard/shared/ashuramaruzxc" = { };
  sops.secrets."wireguard/shared/faputa" = { };

  # These services listen on the address assigned by wg-quick
  systemd.services =
    lib.attrsets.genAttrs
      [
        "bazarr"
        "lidarr"
        "podman-byparr"
        "podman-transmission_private"
        "prowlarr"
        "radarr"
        "readarr"
        "redis-ecoflow_exporter"
        "sonarr"
      ]
      (_: {
        requires = [ "wg-quick-wireguard0.service" ];
        after = [ "wg-quick-wireguard0.service" ];
      });

  networking.wg-quick.interfaces.wireguard0 = {
    address = [
      "172.16.31.1/24"
    ];
    listenPort = 51280;
    privateKeyFile = config.sops.secrets."wireguard/server".path;
    postUp = ''
      # Isolate WireGuard peers from each other (host-client traffic only)
      ${iptables} -I FORWARD 1 -i wireguard0 -o wireguard0 -j DROP
      ${ip6tables} -I FORWARD 1 -i wireguard0 -o wireguard0 -j DROP
      # Restrict faputa (172.16.31.3) to host FreshRSS (443) and DNS (53) only
      ${iptables} -I FORWARD 1 -i wireguard0 -s 172.16.31.3/32 -j DROP
      ${iptables} -N wg-faputa-in 2>/dev/null || ${iptables} -F wg-faputa-in
      ${iptables} -A wg-faputa-in -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
      ${iptables} -A wg-faputa-in -p tcp --dport 443 -j ACCEPT
      ${iptables} -A wg-faputa-in -p udp --dport 443 -j ACCEPT
      ${iptables} -A wg-faputa-in -p udp --dport 53 -j ACCEPT
      ${iptables} -A wg-faputa-in -p tcp --dport 53 -j ACCEPT
      ${iptables} -A wg-faputa-in -j DROP
      ${iptables} -I INPUT 1 -i wireguard0 -s 172.16.31.3/32 -j wg-faputa-in
      ${iptables} -t nat -A PREROUTING -i ${wanInterface} -p tcp --dport 45565 -j DNAT --to-destination 172.16.31.2:25565
      ${iptables} -t nat -A POSTROUTING -o wireguard0 -d 172.16.31.2 -p tcp --dport 25565 -j SNAT --to-source 172.16.31.1
      ${iptables} -A FORWARD -i ${wanInterface} -o wireguard0 -d 172.16.31.2 -p tcp --dport 25565 -m conntrack --ctstate NEW,ESTABLISHED,RELATED -j ACCEPT
      ${iptables} -A FORWARD -i wireguard0 -o ${wanInterface} -s 172.16.31.2 -p tcp --sport 25565 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    '';
    postDown = ''
      ${iptables} -D INPUT -i wireguard0 -s 172.16.31.3/32 -j wg-faputa-in || true
      ${iptables} -F wg-faputa-in || true
      ${iptables} -X wg-faputa-in || true
      ${iptables} -D FORWARD -i wireguard0 -s 172.16.31.3/32 -j DROP || true
      ${iptables} -D FORWARD -i wireguard0 -o wireguard0 -j DROP || true
      ${ip6tables} -D FORWARD -i wireguard0 -o wireguard0 -j DROP || true
      ${iptables} -t nat -D PREROUTING -i ${wanInterface} -p tcp --dport 45565 -j DNAT --to-destination 172.16.31.2:25565
      ${iptables} -t nat -D POSTROUTING -o wireguard0 -d 172.16.31.2 -p tcp --dport 25565 -j SNAT --to-source 172.16.31.1
      ${iptables} -D FORWARD -i ${wanInterface} -o wireguard0 -d 172.16.31.2 -p tcp --dport 25565 -m conntrack --ctstate NEW,ESTABLISHED,RELATED -j ACCEPT
      ${iptables} -D FORWARD -i wireguard0 -o ${wanInterface} -s 172.16.31.2 -p tcp --sport 25565 -m conntrack --ctstate ESTABLISHED,RELATED -j ACCEPT
    '';
    peers = [
      # ashuramaru@rt-be88u
      {
        publicKey = "p0qF2t3vv12KUHRjInJEP75J/+azaIOPw290vh8oXTE=";
        presharedKeyFile = config.sops.secrets."wireguard/shared/ashuramaruzxc".path;
        allowedIPs = [
          "172.16.31.2/32"
        ];
      }
      # faputa
      {
        publicKey = "RnGD2r5Np06J7I5tr+TU6S/SMBCCXBhAeb9/+0HD73I=";
        presharedKeyFile = config.sops.secrets."wireguard/shared/faputa".path;
        allowedIPs = [
          "172.16.31.3/32"
        ];
      }
    ];
  };
}
