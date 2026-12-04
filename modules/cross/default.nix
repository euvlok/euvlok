{ euvlokInputs, isDarwin }:
{ lib, ... }:
{
  imports = [
    ../data.nix
    (lib.modules.importApply ./nix { inherit euvlokInputs isDarwin; })
    (lib.modules.importApply ./nixpkgs.nix { inherit euvlokInputs; })
    ./packages.nix
  ];
}
