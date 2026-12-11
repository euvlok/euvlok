{ osConfig, ... }:
let
  colors = osConfig.lib.stylix.colors.withHashtag;
in
{
  rum.programs.alacritty.enable = true;
  rum.programs.alacritty.settings = {
    terminal.shell = "fish";
    window = {
      padding = {
        x = 5;
        y = 5;
      };
      opacity = osConfig.stylix.opacity.terminal;
    };
    font = {
      size = 10;
      normal = {
        family = osConfig.stylix.fonts.monospace.name;
        style = "Regular";
      };
    };
    colors = {
      primary = {
        foreground = colors.base05;
        background = colors.base00;
        bright_foreground = colors.base07;
      };
      selection = {
        text = colors.base05;
        background = colors.base02;
      };
      cursor = {
        text = colors.base00;
        cursor = colors.base05;
      };
      normal = {
        black = colors.base00;
        white = colors.base05;
        inherit (colors)
          red
          green
          yellow
          blue
          magenta
          cyan
          ;
      };
      bright = {
        black = colors.base03;
        white = colors.base07;
        red = colors.bright-red;
        green = colors.bright-green;
        yellow = colors.bright-yellow;
        blue = colors.bright-blue;
        magenta = colors.bright-magenta;
        cyan = colors.bright-cyan;
      };
    };
  };
}
