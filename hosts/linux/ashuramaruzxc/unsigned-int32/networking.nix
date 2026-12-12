{ config, lib, ... }:
{
  sops.secrets.tailscale_auth = { };
  networking = {
    hostName = "unsigned-int32";
    hostId = "ab5d64f5";
    nat = {
      enable = true;
      enableIPv6 = true;
      externalInterface = "enp57s0";
      internalInterfaces = [ "ve-+" ];
    };
    networkmanager = {
      enable = true;
      unmanaged = [ "interface-name:ve-*" ];
      wifi.powersave = false;
      ensureProfiles.profiles.ethernet = {
        ethernet.wake-on-lan = 64;
        ipv4.routing-rule1 = "priority 2500 to 172.16.31.1/32 table 254";
      };
    };
    firewall = {
      enable = true;
      allowPing = true;
      allowedUDPPorts = [
        25565
        15800
      ];
      allowedTCPPorts = [
        80
        443
      ];
      interfaces.enp57s0.allowedTCPPorts = [ 57255 ];
      interfaces.enp59s0.allowedTCPPorts = [ 57255 ];
      # The tailnet policy permits SSH only from unsigned-int8
      interfaces.${config.services.tailscale.interfaceName}.allowedTCPPorts = [ 22 ];
      extraCommands = ''
        ip46tables -I nixos-fw 1 ! -i ${config.services.tailscale.interfaceName} -p tcp --dport 22 -j nixos-fw-refuse
        ip46tables -I nixos-fw 1 -i lo -p tcp --dport 22 -j nixos-fw-accept
      '';
    };
  };
  services.resolved.enable = true;
  services.openssh = {
    enable = true;
    allowSFTP = true;
    openFirewall = false;
    ports = [
      22
      57255
    ];
    hostKeys = [
      {
        type = "mldsa44-ed25519";
        path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
      }
    ];
    settings = {
      UseDns = true;
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = true;
      PermitRootLogin = "prohibit-password";
    };
    listenAddresses = [
      {
        addr = "0.0.0.0";
      }
      {
        addr = "[::]";
      }
    ];
  };
  services.wg-netmanager.enable = true;
  networking.wireguard.enable = true;
  services.v2raya.enable = true;
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "both";
    openFirewall = true;
    authKeyFile = config.sops.secrets.tailscale_auth.path;
    # Tag requests are supported by `tailscale up`, not `tailscale set`
    extraUpFlags = [
      "--advertise-tags=tag:unsigned-int32"
      "--ssh=false"
    ];
    extraSetFlags = [
      "--ssh=false"
      "--accept-routes=true"
      "--accept-dns=true"
    ];
  };
  systemd.services.NetworkManager-wait-online.enable = lib.modules.mkForce false;
  systemd.network.wait-online.enable = false;
}
