{
  config,
  inputs,
  lib,
  ...
}:
{
  euvlok.hosts.blind-faith = {
    owner = "lay-by";
    class = "nixos";
    system = "x86_64-linux";
    runner = "ubuntu-26.04";
    modules = [
      (import ../../../slop/artcraft { inherit inputs; })
      (lib.modules.importApply ../../../hosts/linux/lay-by/blind-faith {
        sharedModule = config.flake.nixosModules.default;
        stylixModule = inputs.stylix.nixosModules.stylix;
        homeModule = lib.modules.importApply ../../../hosts/linux/lay-by/blind-faith/home/home.nix {
          hjemModule = config.flake.nixosModules.hjem;
          hyprsm = inputs.hyprsm.packages.x86_64-linux.hyprsm;
          personalModule = ../../../hosts/hjem/lay-by;
          sharedModule = config.flake.hjemModules.default;
          inherit (inputs) stylix;
          spicetify = inputs.spicetify-nix;
        };
      })
    ];
  };
}
