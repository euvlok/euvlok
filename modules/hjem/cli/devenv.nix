{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.euvlok.home.devenv.enable = lib.options.mkEnableOption "devenv" // {
    default = true;
  };

  config = lib.modules.mkIf config.euvlok.home.devenv.enable {
    packages = [ pkgs.devenv ];
  };
}
