{ euvlokInputs }:
{ _class, lib, ... }:
let
  darwin = _class == "darwin";
  provider = if darwin then "determinateNix" else "nix";
in
{
  imports = [
    (lib.modules.mkAliasOptionModule
      [ "euvlok" "nix" "settings" ]
      [
        provider
        (if darwin then "customSettings" else "settings")
      ]
    )
    (lib.modules.mkAliasOptionModule [ "euvlok" "nix" "registry" ] [ provider "registry" ])
    ./parallelism.nix
    (lib.modules.importApply ./registry.nix { inherit euvlokInputs; })
    ./settings.nix
  ];
}
