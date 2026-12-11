{
  config,
  inputs,
  lib,
  ...
}:
{

  euvlok.hosts.faputa = {
    owner = "bigshaq9999";
    class = "darwin";
    system = "aarch64-darwin";
    runner = "macos-latest";
    modules = [
      (lib.modules.importApply ../../../hosts/darwin/bigshaq9999/faputa {
        sharedModules = [
          config.flake.darwinModules.default
          config.flake.darwinModules.zsh
        ];
        homeModule = lib.modules.importApply ../../../hosts/darwin/bigshaq9999/faputa/home.nix {
          hjemModule = config.flake.darwinModules.hjem;
          personalModule = ../../../hosts/hjem/bigshaq9999;
          inherit (inputs) raycast;
          sharedModule = config.flake.hjemModules.default;
        };
      })
    ];
  };

  euvlok.hosts.nanachi = {
    owner = "bigshaq9999";
    class = "nixos";
    system = "x86_64-linux";
    runner = "ubuntu-26.04";
    modules = [
      (lib.modules.importApply ../../../hosts/linux/bigshaq9999/nanachi {
        sharedModule = config.flake.nixosModules.default;
        homeModule = lib.modules.importApply ../../../hosts/linux/bigshaq9999/nanachi/home.nix {
          hjemModule = config.flake.nixosModules.hjem;
          personalModule = ../../../hosts/hjem/bigshaq9999;
          sharedModule = config.flake.hjemModules.default;
        };
      })
    ];
  };
}
