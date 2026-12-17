{
  pkgs,
  lib,
  ...
}:
{
  imports = [
    ../shared/system/android.nix
    ../shared/system/containers.nix
    ../shared/system/firmware.nix
    ../shared/system/fonts.nix
    ../shared/system/hyperv.nix
    ../shared/system/lxc.nix
    ../shared/system/settings.nix
    ./hardware-configuration.nix
    ./services/default.nix
    ./settings.nix
    ./users.nix
    ./wireguard.nix
  ];

  security.protectKernelImage = true;

  # Log crash metadata to journald/Loki without writing process memory dumps
  # (TLS keys, SOPS secrets, Vaultwarden/Stalwart heap) to disk
  systemd.coredump.settings.Coredump = {
    Storage = "none";
    ProcessSizeMax = 0;
  };

  boot.kernel.sysctl = {
    "kernel.sysrq" = 0;
    # Block unprivileged io_uring while keeping CAP_SYS_ADMIN (QEMU/libvirt)
    # and allowing a future kernel.io_uring_group opt-in for PostgreSQL 18
    "kernel.io_uring_disabled" = 1;
    # Keep BBR congestion control on the mainline LTS kernel
    "net.core.default_qdisc" = "fq";
    "net.ipv4.tcp_congestion_control" = "bbr";
  };

  programs = {
    # Do not open KDE Connect ports (TCP/UDP 1714-1764) on WAN
    kdeconnect.enable = lib.modules.mkForce false;
    gnupg.dirmngr.enable = true;
    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
      enableExtraSocket = true;
      pinentryPackage = pkgs.pinentry-curses;
    };
  };
  virtualisation.kvmfr.enable = lib.modules.mkForce false;

  virtualisation.oci-containers.containers.byparr = {
    image = "ghcr.io/thephaseless/byparr:latest";
    autoStart = true;
    environment = {
      HOST = "0.0.0.0";
      PORT = "8191";
    };
    ports = [ "172.16.31.1:8191:8191/tcp" ];
    extraOptions = [
      "--cap-drop=ALL"
      "--security-opt=no-new-privileges"
    ];
  };
  environment.shells = lib.attrsets.attrValues { inherit (pkgs) zsh bash fish; };

  euvlok.nixos.locale = {
    enable = true;
    timeZone = "Europe/Berlin";
  };

  hardware.bluetooth.enable = lib.modules.mkForce false;
  services.avahi.enable = lib.modules.mkForce false;
  services.lact.enable = lib.modules.mkForce false;

  system.stateVersion = "26.11";
}
