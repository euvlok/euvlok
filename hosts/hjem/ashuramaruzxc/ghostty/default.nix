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
      font-family = [
        "Berkeley Mono Variable"
        "Maple Mono NF CN"
      ];
      font-family-italic = "Maple Mono NF CN";
      font-family-bold-italic = "Maple Mono NF CN";
      font-variation = [
        "wdth=100"
        "wght=400"
        "slnt=0"
      ];
      font-variation-bold = [
        "wdth=100"
        "wght=700"
        "slnt=0"
      ];
      font-feature = [ "+calt" ];
      # Linux 96 DPI vs macOS 72 DPI
      font-size = if isDarwin then 14.5 else 12.5;
      adjust-cell-height = "-2%";
      custom-shader = [ "${config.xdg.config.directory}/ghostty/shaders/snow.glsl" ];
      custom-shader-animation = true;
    };
  };
}
