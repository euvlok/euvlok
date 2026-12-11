{ lib, pkgs, ... }:
{
  rum.programs.fzf = {
    enable = lib.mkDefault true;
    package = pkgs.unstable.fzf;
    integrations.fish.enable = true;
    integrations.zsh.enable = !pkgs.stdenv.hostPlatform.isDarwin;
  };
}
