{
  config,
  lib,
  ...
}:
{
  imports = [ ../../shared/ghostty ];

  config = lib.modules.mkIf config.rum.programs.ghostty.enable {
    rum.programs.ghostty.settings = {
      font-size = 16;
    };
  };
}
