{ lib, pkgs, ... }:
{
  rum.programs.direnv = {
    enable = lib.mkDefault true;
    integrations.fish.enable = true;
    integrations.zsh.enable = !pkgs.stdenv.hostPlatform.isDarwin;
  };
}
