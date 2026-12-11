{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.programs.nh.enable = lib.mkEnableOption "nh";
  config = lib.mkIf config.programs.nh.enable {
    packages = [ pkgs.nh ];
    environment.sessionVariables.NH_FLAKE = "/etc/nixos";
  };
}
