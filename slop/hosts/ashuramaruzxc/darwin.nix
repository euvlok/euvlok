{ lib, ... }: {
  programs.pared.enable = lib.modules.mkForce false;
}
