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
    {
      # Extend nix-darwin's host key types without replacing its generator
      options.services.openssh.hostKeys = lib.options.mkOption {
        type = lib.types.listOf (
          lib.types.submodule {
            options.type = lib.options.mkOption {
              type = lib.types.enum [ "mldsa44-ed25519" ];
            };
          }
        );
      };
    }
  ];
  system.primaryUser = "ashuramaru";

  nixpkgs.hostPlatform = "aarch64-darwin";

  security.pam.services.sudo_local.touchIdAuth = true;
  services.openssh = {
    enable = true;
    hostKeys = [
      {
        type = "mldsa44-ed25519";
        path = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
      }
    ];
  };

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

  users.users =
    let
      ssh-keys = import ../../../keys/ashuramaru.nix;
    in
    {
      ashuramaru = {
        home = "/Users/ashuramaru";
        description = "Maria Głowata";
        openssh.authorizedKeys.keys = ssh-keys;
        shell = pkgs.zsh;
      };
    };

  programs = {
    gnupg.agent.enable = true;
    gnupg.agent.enableSSHSupport = false;
    nix-index.enable = true;
    # Environment
  };

  environment.systemPackages = lib.attrsets.attrValues {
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
      gnupg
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
  # instead of nix-darwin's NixOS VM builder
  determinateNix.determinateNixd.builder.state = "enabled";
}
