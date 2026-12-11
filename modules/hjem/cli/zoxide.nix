{ lib, ... }:
{
  rum.programs.zoxide = {
    enable = lib.mkDefault true;
    integrations = {
      fish.enable = true;
      nushell.enable = true;
      zsh.enable = true;
    };
  };
}
