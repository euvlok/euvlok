{ codexDesktop }:
{ lib, ... }:
{
  imports = [
    ../clients.nix
    ./secrets.nix
    (lib.modules.importApply ../../codex/linux.nix { inherit codexDesktop; })
  ];
}
