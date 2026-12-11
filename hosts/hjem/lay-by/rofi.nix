{ osConfig, pkgs, ... }:
let
  inherit (osConfig.lib.stylix.colors.withHashtag)
    base00
    base01
    base05
    base08
    base0B
    base0C
    ;
in
{
  packages = [ pkgs.unstable.rofi ];
  xdg.config.files."rofi/config.rasi".text = ''
    configuration {
      modi: "drun,run,filebrowser,ssh,window";
      show-icons: true;
      display-drun: " Apps";
      display-run: " Run";
      display-filebrowser: " Files";
      display-window: " Windows";
      display-ssh: " SSH";
      drun-display-format: "{name}";
      window-format: "{w} · {c} · {t}";
    }
    @theme "rofi"
  '';
  xdg.data.files."rofi/themes/rofi.rasi".source = ./rofi.rasi;
  xdg.data.files."rofi/themes/colors.rasi".text = ''
    * {
      background: ${base00};
      background-alt: ${base01};
      foreground: ${base05};
      selected: ${base0B};
      active: ${base0C};
      urgent: ${base08};
      font: "${osConfig.stylix.fonts.monospace.name}";
    }
  '';
}
