{
  config,
  inputs,
  lib,
  ...
}:
let
  personalModule = ../../../hosts/hjem/ashuramaruzxc;
  sharedHomeModule = config.flake.hjemModules.default;
  sharedNixosModule = config.flake.nixosModules.default;
  tenjinCaModule = ../../../hosts/shared/tenjin-ca.nix;
  catppuccinModule = lib.modules.importApply ../../../hosts/hjem/ashuramaruzxc/catppuccin.nix {
    catppuccinGtkModule = config.flake.hjemModules.catppuccin-gtk;
  };
  jetbrainsModule =
    { euvlokData, ... }:
    {
      nixpkgs.overlays = [
        (import ../../../hosts/hjem/ashuramaruzxc/jetbrains.nix {
          inherit euvlokData;
          jetbrainsPlugins = inputs.nix-jetbrains-plugins;
        })
      ];
    };

  aiToolsModule = {
    nixpkgs.overlays = [
      (final: _: {
        aiTools = import ../../../packages/ai-tools.nix {
          inherit inputs;
          inherit (final.stdenv.hostPlatform) system;
        };
      })
    ];
    hjem.users.ashuramaru =
      { pkgs, ... }:
      {
        imports = [
          (lib.modules.importApply ../../../hosts/hjem/ashuramaruzxc/ai.nix { inherit (inputs) ai; })
        ];
        sops.secrets = {
          context7_api_key = { };
          forjego_tenjin = { };
        };
        euvlok.home.antigravity-cli.package = pkgs.eupkgs.antigravity-cli;
        packages = [ pkgs.eupkgs.omp ];
      };
  };

  /**
    Build the selected cursor theme with its converter isolated on Python 3.14

    # Inputs

    `pkgs`
    : Package set for the host using the cursors

    # Type

    ```
    animeCursorsPackage :: Pkgs -> Derivation
    ```

    # Examples
    :::{.example}
    ## Select the Hakurei Reimu variant

    ```nix
    animeCursorsPackage pkgs
    => the Hakurei Reimu cursor theme for pkgs.stdenv.hostPlatform
    ```

    :::
  */
  animeCursorsPackage =
    pkgs:
    let
      cursorPackages =
        (pkgs.callPackage "${inputs.anime-cursors-source}/pkgs" {
          cursorgenSrc = inputs.cursorgen-source;
        }).overrideScope
          (
            final: _: {
              cursorgen = pkgs.python314Packages.callPackage "${inputs.cursorgen-source}/pkgs/cursorgen.nix" { };
              # Scope the newer dependencies to the converter
              converter =
                (pkgs.python314Packages.callPackage "${inputs.anime-cursors-source}/pkgs/converter.nix" {
                  inherit (final) cursorgen;
                  inherit (final.pythonPackages) msgspec platformdirs;
                }).overridePythonAttrs
                  (old: {
                    # Allow Nixpkgs' uv-build 0.13 until upstream widens its bound
                    # https://redirect.github.com/4evy/anime-cursors/blob/72e37ac5ad2fd2b2098353603467155f75c8e362/pyproject.toml
                    postPatch = (old.postPatch or "") + ''
                      substituteInPlace pyproject.toml \
                        --replace-fail 'uv_build>=0.11.28,<0.13' 'uv_build>=0.11.28,<0.14'
                    '';
                  });
            }
          );
    in
    (cursorPackages.cursors.override { themes = [ "hakurei-reimu" ]; }).variants.hakurei-reimu;

  mkHomeModule =
    path: extraArgs:
    lib.modules.importApply path (
      {
        inherit
          animeCursorsPackage
          catppuccinModule
          personalModule
          ;
        hjemModule = config.flake.nixosModules.hjem;
        sharedModule = sharedHomeModule;
      }
      // extraArgs
    );
in
{
  euvlok.hosts = {
    unsigned-int16 = {
      owner = "ashuramaruzxc";
      class = "nixos";
      system = "aarch64-linux";
      runner = "ubuntu-24.04-arm";
      builder = inputs.nixos-raspberrypi.lib.nixosSystem;
      modules = [
        tenjinCaModule
        jetbrainsModule
        (lib.modules.importApply ../../../hosts/linux/ashuramaruzxc/unsigned-int16 {
          sharedModule = sharedNixosModule;
          homeModule = mkHomeModule ../../../hosts/linux/ashuramaruzxc/unsigned-int16/home.nix { };
          diskoModule = inputs.disko-rpi.nixosModules.disko;
          flatpakModule = inputs.flatpak-declarative.nixosModules.default;
          raspberryPiModules = [
            inputs.nixos-raspberrypi.nixosModules.usb-gadget-ethernet
            inputs.nixos-raspberrypi.nixosModules.raspberry-pi-5.base
            inputs.nixos-raspberrypi.nixosModules.raspberry-pi-5.bluetooth
            inputs.nixos-raspberrypi.nixosModules.raspberry-pi-5.display-vc4
            inputs.nixos-raspberrypi.nixosModules.raspberry-pi-5.page-size-16k
          ];
        })
      ];
    };

    unsigned-int32 = {
      owner = "ashuramaruzxc";
      class = "nixos";
      system = "x86_64-linux";
      runner = "ubuntu-26.04";
      modules = [
        tenjinCaModule
        jetbrainsModule
        aiToolsModule
        (lib.modules.importApply ../../../hosts/linux/ashuramaruzxc/unsigned-int32 {
          sharedModule = sharedNixosModule;
          homeModule = mkHomeModule ../../../hosts/linux/ashuramaruzxc/unsigned-int32/home.nix {
            codexDesktop = inputs.codex-desktop-linux.packages.x86_64-linux.codex-desktop;
          };
          flatpakModule = inputs.flatpak-declarative.nixosModules.default;
        })
      ];
    };

    unsigned-int64 = {
      owner = "ashuramaruzxc";
      class = "nixos";
      system = "x86_64-linux";
      runner = "ubuntu-26.04";
      modules = [
        tenjinCaModule
        (lib.modules.importApply ../../../hosts/linux/ashuramaruzxc/unsigned-int64 {
          sharedModule = sharedNixosModule;
          ecolinkerModule = inputs.ecolinker.nixosModules.default;
          homeModule = lib.modules.importApply ../../../hosts/linux/ashuramaruzxc/unsigned-int64/home.nix {
            inherit
              catppuccinModule
              personalModule
              ;
            coreModule = config.flake.hjemModules.core;
            hjemModule = config.flake.nixosModules.hjem;
            serverModule = config.flake.hjemModules.server;
            serverPersonalModule = ../../../hosts/hjem/ashuramaruzxc/server.nix;
            sharedModule = sharedHomeModule;
          };
        })
      ];
    };

    unsigned-int8 = {
      owner = "ashuramaruzxc";
      class = "darwin";
      system = "aarch64-darwin";
      runner = "macos-latest";
      modules = [
        tenjinCaModule
        jetbrainsModule
        aiToolsModule
        (lib.modules.importApply ../../../hosts/darwin/ashuramaruzxc/unsigned-int8 {
          containerPackage = inputs.nixpkgs.legacyPackages.aarch64-darwin.container;
          sharedModules = [
            config.flake.darwinModules.default
            config.flake.darwinModules.zsh
          ];
          homeModule = lib.modules.importApply ../../../hosts/darwin/ashuramaruzxc/unsigned-int8/home.nix {
            inherit personalModule;
            inherit (inputs) raycast;
            hjemModule = config.flake.darwinModules.hjem;
            sharedModule = sharedHomeModule;
          };
          homebrewModule = inputs.nix-homebrew.darwinModules.nix-homebrew;
          homebrewTaps = {
            "homebrew/homebrew-core" = inputs.homebrew-core-source;
            "homebrew/homebrew-cask" = inputs.homebrew-cask-source;
            "cfergeau/homebrew-crc" = inputs.homebrew-crc-source;
          };
        })
      ];
    };
  };
}
