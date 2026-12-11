{
  cursorName,
  cursorPackage,
  size ? 32,
  iconName ? "breeze-dark",
  iconPackage,
}:
{
  config,
  lib,
  osConfig,
  pkgs,
  ...
}:
let
  theme = "${cursorPackage}/share/icons/${cursorName}";
  index = pkgs.writeTextFile {
    name = "default-cursor-theme";
    destination = "/share/icons/default/index.theme";
    text = ''
      [Icon Theme]
      Name=Default
      Comment=Default Cursor Theme
      Inherits=${cursorName}
    '';
  };
  iconLinks = prefix: {
    "${prefix}/default/index.theme".source = "${index}/share/icons/default/index.theme";
    "${prefix}/${cursorName}".source = theme;
  };
in
{
  packages = [ index ];
  xdg.data.files = iconLinks "icons";
  files = iconLinks ".icons" // {
    ".Xresources".text = ''
      Xcursor.theme: ${cursorName}
      Xcursor.size: ${toString size}
    '';
  };
  euvlok.home.activation = ''
    if [ -n "''${DISPLAY:-}" ]; then
      ${lib.meta.getExe pkgs.xrdb} -merge "$HOME/.Xresources"
    fi
  '';

  rum.misc.gtk = {
    enable = true;
    packages = [
      iconPackage
      cursorPackage
    ];
    settings = {
      icon-theme-name = iconName;
      cursor-theme-name = cursorName;
      cursor-theme-size = size;
    };
  };

  euvlok.catppuccinGtk = {
    enable = true;
    inherit (osConfig.catppuccin) accent flavor;
    size = "standard";
    rimless = true;
  };

  environment.sessionVariables = {
    XCURSOR_THEME = cursorName;
    XCURSOR_SIZE = toString size;
    XCURSOR_PATH = "/etc/profiles/per-user/${config.user}/share/icons\${XCURSOR_PATH:+:$XCURSOR_PATH}";
    GTK_CSD = "0";
    GOPATH = "${config.directory}/.go";
    GEM_HOME = "${config.directory}/.gems";
    GEM_PATH = "${config.directory}/.gems";
  };
}
