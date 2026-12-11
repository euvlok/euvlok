{ lib, pkgs, ... }:
let
  name = "bigshaq9999";
  email = "97749920+bigshaq9999@users.noreply.github.com";
in
{
  programs = {
    gh.gitCredentialHelper.enable = true;
    gitui.enable = lib.modules.mkForce false;
    gh.enable = true;
  };
  packages = [ pkgs.git-lfs ];
  rum.programs.git.settings = {
    user = { inherit name email; };
    filter.lfs = {
      clean = "${lib.getExe pkgs.git-lfs} clean -- %f";
      smudge = "${lib.getExe pkgs.git-lfs} smudge -- %f";
      process = "${lib.getExe pkgs.git-lfs} filter-process";
      required = true;
    };
  };
}
