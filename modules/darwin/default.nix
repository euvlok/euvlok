{ euvlokInputs }:
{ lib, ... }:
{
  imports = [
    (lib.modules.importApply ../cross { inherit euvlokInputs; })
    ./nix.nix
    ./system.nix
    ./xdg.nix
    (lib.modules.importApply ../../slop/apple/intelligence.nix { inherit euvlokInputs; })
  ];
}
