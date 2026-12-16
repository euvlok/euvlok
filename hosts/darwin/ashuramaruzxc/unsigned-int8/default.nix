{
  containerPackage,
  homeModule,
  homebrewModule,
  homebrewTaps,
  sharedModules,
}:
{ lib, ... }:
{
  imports = sharedModules ++ [
    ../../shared.nix
    ./brew.nix
    (lib.modules.importApply ./configuration.nix { inherit containerPackage; })
    homeModule
    ./system.nix
    homebrewModule
    ./nix-homebrew.nix
    { sops.defaultSopsFile = ../../../../secrets/ashuramaruzxc/shared.yaml; }
    {
      nix-homebrew = {
        enable = true;
        user = "ashuramaru";
        taps = homebrewTaps;
        autoMigrate = true;
      };
    }
  ];
}
