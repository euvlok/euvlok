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

  # Headless Plasma Wayland needs an active user session for krdpserver; wait
  # for WireGuard so 172.16.31.1 exists before krdpserver binds to it
  services.displayManager.autoLogin = {
    enable = true;
    user = "ashuramaru";
  };
  systemd.services.plasmalogin = {
    after = [ "wg-quick-wireguard0.service" ];
    wants = [ "wg-quick-wireguard0.service" ];
  };

  systemd.user.services."app-org.kde.krdpserver" = {
    overrideStrategy = "asDropin";
    wantedBy = [ "plasma-workspace.target" ];
    unitConfig.ConditionUser = "ashuramaru";
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = "2s";
      ExecStartPre = pkgs.writeShellScript "krdp-pre-start" ''
        cert_dir="$HOME/.local/share/krdpserver"
        cert="$cert_dir/krdp.crt"
        key="$cert_dir/krdp.key"
        if [ ! -s "$cert" ] || [ ! -s "$key" ]; then
          ${lib.meta.getExe' pkgs.coreutils "mkdir"} -p "$cert_dir"
          ${lib.meta.getExe pkgs.openssl} req -x509 -newkey rsa:2048 -nodes \
            -keyout "$key" -out "$cert" -days 3650 \
            -subj "/CN=unsigned-int64.tenjin.com"
          ${lib.meta.getExe' pkgs.coreutils "chmod"} 0600 "$key"
        fi
        # Pre-authorize org.kde.krdpserver in KDE's MegaAuth permission store so
        # PortalSession skips interactive consent dialogs while preserving
        # mapping_id for accurate HiDPI/Retina pointer scaling
        ${lib.meta.getExe' pkgs.systemd "busctl"} --user call \
          org.freedesktop.impl.portal.PermissionStore \
          /org/freedesktop/impl/portal/PermissionStore \
          org.freedesktop.impl.portal.PermissionStore \
          SetPermission sbsas kde-authorized true remote-desktop org.kde.krdpserver 1 yes || true
      '';
      ExecStart = [
        ""
        "${lib.meta.getExe' pkgs.kdePackages.krdp "krdpserver"} --address 172.16.31.1 --port 3389 --certificate %h/.local/share/krdpserver/krdp.crt --certificate-key %h/.local/share/krdpserver/krdp.key"
      ];
      # Lock the autologged-in Plasma session immediately on startup so a
      # physical KVM sees only the lockscreen before/between RDP connections
      ExecStartPost = "-${lib.meta.getExe' pkgs.systemd "busctl"} --user call org.freedesktop.ScreenSaver /ScreenSaver org.freedesktop.ScreenSaver Lock";
    };
  };

  system.stateVersion = "26.11";
}
