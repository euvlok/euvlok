{ euvlokInputs }:
{ lib, ... }:
{
  imports = [
    ../data.nix
    (lib.modules.importApply ./nix { inherit euvlokInputs; })
    (lib.modules.importApply ./nixpkgs.nix { inherit euvlokInputs; })
    ./packages.nix
    (lib.modules.importApply ./sops.nix { inherit euvlokInputs; })
  ];
}
