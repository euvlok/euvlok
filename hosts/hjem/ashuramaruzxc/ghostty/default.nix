{
  config,
  lib,
  pkgs,
  ...
}:
let
  isDarwin = pkgs.stdenvNoCC.hostPlatform.isDarwin;
  snowShader = pkgs.writeText "ghostty-snow.glsl" ''
    #define Y_IS_DOWN ${if isDarwin then "1" else "0"}
    #define LINEAR_COLOR ${if isDarwin then "0" else "1"}
    ${lib.strings.fileContents ./snow.glsl}
  '';
in
{
  config = lib.modules.mkIf config.rum.programs.ghostty.enable {
    xdg.config.files."ghostty/shaders/snow.glsl".source = snowShader;

    rum.programs.ghostty.settings = {
      custom-shader = [ "${config.xdg.config.directory}/ghostty/shaders/snow.glsl" ];
      custom-shader-animation = true;
    };
  };
}
