{ euvlokInputs }:
{ lib, ... }:
{
  imports = [
    euvlokInputs.determinate.darwinModules.default
    (lib.modules.importApply ../cross { inherit euvlokInputs; })
    ./nix.nix
    (lib.modules.importApply ./sops.nix { inherit euvlokInputs; })
    ./system.nix
    ./xdg.nix
    (lib.modules.importApply ../../slop/apple/intelligence.nix { inherit euvlokInputs; })
  ];
}
