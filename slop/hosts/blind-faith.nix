{ pkgs, ... }:
{
  imports = [ ./clients.nix ];
  packages = [ pkgs.antigravity-ide-fhs ];
}
