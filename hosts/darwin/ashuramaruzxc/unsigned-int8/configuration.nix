{ containerPackage }:
{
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

  sops = {
    age.plugins = [ pkgs.age-plugin-fido2-hmac ];
    # sops-nix's Darwin module replaces PATH with only the plugin bin dir,
    # dropping system tools (hdiutil, newfs_hfs, mount) used on macOS
    environment.PATH = lib.modules.mkForce "${
      lib.strings.makeBinPath [ pkgs.age-plugin-fido2-hmac ]
    }:/usr/bin:/bin:/usr/sbin:/sbin";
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

  # Use Determinate's native macOS Virtualization.framework Linux builder
  determinateNix.determinateNixd.builder.state = "enabled";
}
