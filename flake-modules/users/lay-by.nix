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
      { nixpkgs.overlays = [ inputs.artcraft.overlays.default ]; }
      (lib.modules.importApply ../../hosts/linux/lay-by/blind-faith {
        sharedModule = config.flake.nixosModules.default;
        stylixModule = inputs.stylix.nixosModules.stylix;
        homeModule = lib.modules.importApply ../../hosts/linux/lay-by/blind-faith/home.nix {
          homeManagerModule = inputs.home-manager.nixosModules.home-manager;
          personalModule = ../../hosts/hm/lay-by;
          sharedModule = config.flake.homeModules.integrated;
          spicetify = inputs.spicetify-nix;
        };
      })
    ];
  };
}
