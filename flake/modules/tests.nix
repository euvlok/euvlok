{ providerInputs }:
{
  config,
  lib,
  ...
}:
let
  linuxSystem = "x86_64-linux";
  darwinSystem = "aarch64-darwin";
  pkgs = import providerInputs.nixpkgs { system = linuxSystem; };

  nixosConsumer = providerInputs.nixpkgs.lib.nixosSystem {
    modules = [
      config.flake.nixosModules.default
      {
        nixpkgs.hostPlatform = linuxSystem;
        boot.loader.grub.devices = [ "nodev" ];
        fileSystems."/" = {
          device = "none";
          fsType = "tmpfs";
        };
        system.stateVersion = "26.11";
      }
    ];
  };

  darwinConsumer = providerInputs.nix-darwin.lib.darwinSystem {
    modules = [
      config.flake.darwinModules.default
      {
        nixpkgs.hostPlatform = darwinSystem;
        system.primaryUser = "consumer";
        system.stateVersion = 7;
        users.users.consumer.home = "/Users/consumer";
      }
    ];
  };

  standaloneArgs = {
    system = linuxSystem;
    user = "consumer";
    directory = "/home/consumer";
  };
  standaloneHome = config.flake.lib.hjemConfiguration (
    standaloneArgs
    // {
      modules = [
        config.flake.hjemModules.default
        { euvlok.home.languages.rust.enable = true; }
      ];
    }
  );

  serverHome = config.flake.lib.hjemConfiguration (
    standaloneArgs
    // {
      modules = [
        config.flake.hjemModules.server
        ({ config, options, ... }: {
          assertions = [
            {
              assertion = !(options.euvlok.home ? languages) && !config.rum.programs.ghostty.enable;
              message = "The server profile must not import workstation modules.";
            }
          ];
          rum.programs.fastfetch.enable = true;
          programs.nh.enable = true;
          euvlok.home.mitos.enable = true;
          rum.programs.yazi.enable = true;
        })
      ];
    }
  );

  integratedNixos = providerInputs.nixpkgs.lib.nixosSystem {
    modules = [
      config.flake.nixosModules.default
      config.flake.nixosModules.hjem
      {
        nixpkgs.hostPlatform = linuxSystem;
        nixpkgs.overlays = [
          (_: _: { euvlokPkgsIdentity = true; })
        ];
        system.stateVersion = "26.11";
        users.users.consumer = {
          isNormalUser = true;
          home = "/home/consumer";
        };
        hjem = {
          extraModules = [ config.flake.hjemModules.default ];
          users.consumer = { pkgs, ... }: {
            files.".pkgs-identity".text =
              assert pkgs.euvlokPkgsIdentity;
              "shared";
          };
        };
      }
    ];
  };

  nvidiaGuiConsumer = providerInputs.nixpkgs.lib.nixosSystem {
    modules = [
      config.flake.nixosModules.default
      {
        nixpkgs.hostPlatform = linuxSystem;
        system.stateVersion = "26.11";
        euvlok.nixos = {
          gui.enable = true;
          nvidia.enable = true;
        };
      }
    ];
  };

  hasDesktopPackages = lib.lists.any (
    package: lib.strings.getName package == "pavucontrol"
  ) nvidiaGuiConsumer.config.environment.systemPackages;

  results =
    assert hasDesktopPackages;
    assert integratedNixos.config.hjem.users.consumer.files.".pkgs-identity".text == "shared";
    {
      darwinSystem = darwinConsumer.system.drvPath;
      integratedHome = integratedNixos.config.systemd.units."hjem-activate@.service".unit.drvPath;
      nixosSystem = nixosConsumer.config.system.build.toplevel.drvPath;
      serverHome = serverHome.activate.drvPath;
      standaloneHome = standaloneHome.activate.drvPath;
    };
in
{

  perSystem =
    { system, ... }:
    lib.attrsets.optionalAttrs (system == linuxSystem) {
      checks.module-consumers =
        pkgs.runCommand "euvlok-module-consumers"
          {
            payload = lib.strings.unsafeDiscardStringContext (lib.strings.toJSON results);
          }
          ''
            mkdir -p "$out"
            printf '%s\n' "$payload" > "$out/results.json"
          '';
    };
}
