{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin;
in
{
  imports = [ ../../shared/ghostty ];

  config = lib.modules.mkIf config.rum.programs.ghostty.enable {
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
    };
  };
}
