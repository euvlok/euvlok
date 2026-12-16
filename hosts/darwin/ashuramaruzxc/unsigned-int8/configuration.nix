{ containerPackage }:
{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ../../../linux/ashuramaruzxc/shared/system/fonts.nix
    ../../../../slop/hosts/ashuramaruzxc/darwin.nix
    ./ssh.nix
  ];
  system.primary.user = "ashuramaru";

  nixpkgs.hostPlatform = "aarch64-darwin";

  security.pam.services.sudo_local.touchIdAuth = true;
  launchd.daemons.tailscaled.config.KeepAlive = true;

  sops = {
    age.plugins = [ pkgs.age-plugin-fido2-hmac ];
    # sops-nix's Darwin module replaces PATH with only the plugin bin dir,
    # dropping system tools (hdiutil, newfs_hfs, mount) used on macOS
    environment.PATH = lib.modules.mkForce "${
      lib.strings.makeBinPath [ pkgs.age-plugin-fido2-hmac ]
    }:/usr/bin:/bin:/usr/sbin:/sbin";
    secrets.tailscale_auth = { };
  };

  # Retry until SOPS and tailscaled are ready
  launchd.daemons.tailscale-autoconnect = {
    path = [ pkgs.jq ];
    script = ''
      set -euo pipefail

      tailscale() {
        ${lib.meta.getExe' pkgs.tailscale "tailscale"} \
          --socket=/var/run/tailscaled.socket "$@"
      }

      state="$(tailscale status --json | jq -er '.BackendState')"
      case "$state" in
        NeedsLogin)
          test -r ${lib.strings.escapeShellArg config.sops.secrets.tailscale_auth.path}
          tailscale up \
            --auth-key=${lib.strings.escapeShellArg "file:${config.sops.secrets.tailscale_auth.path}"} \
            --advertise-tags=tag:unsigned-int8 \
            --timeout=30s
          ;;
        Stopped)
          tailscale up --timeout=30s
          ;;
        Running) ;;
        *)
          echo "Waiting for Tailscale to be ready (state: $state)"
          exit 1
          ;;
      esac

      tailscale set --accept-routes=true --accept-dns=true
    '';
    config = {
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 30;
      StandardOutPath = "/var/log/tailscale-autoconnect.log";
      StandardErrorPath = "/var/log/tailscale-autoconnect.log";
    };
  };

  networking = {
    computerName = "Maria's Macbook Pro 16 M4 Max unsigned-int8";
    hostName = "unsigned-int8";
    localHostName = "unsigned-int8";
    knownNetworkServices = [
      "Ethernet"
      "Thunderbolt Bridge"
      "USB 10/100/1G/2.5G LAN"
      "Wi-Fi"
    ];
  };

  users.users.ashuramaru = {
    home = "/Users/ashuramaru";
    description = "Maria Głowata";
    shell = pkgs.zsh;
  };

  environment.system.packages = lib.attrsets.attrValues {
    container = containerPackage;

    inherit (pkgs)
      # Literally should be bultin but apple being apple
      # Utils
      wireguard-tools
      smartmontools
      # Virtualization
      podman
      podman-compose
      vfkit
      # Android
      android-tools
      scrcpy
      # fine lol
      libfido2
      pinentry_mac
      ;

    inherit (pkgs.eupkgs) soundsource;
  };
  # sops.secrets.gh_token = { };
  # sops.secrets.netrc_creds = { };

  # Determinate owns netrc-file. Additional credentials must be outside the
  # Nix store and registered with Determinate Nixd instead:
  # determinateNix.determinateNixd.authentication.additionalNetrcSources = [
  #   config.sops.secrets.netrc_creds.path
  # ];

  # Use Determinate's native macOS Virtualization.framework Linux builder
  determinateNix.determinateNixd.builder.state = "enabled";
}
