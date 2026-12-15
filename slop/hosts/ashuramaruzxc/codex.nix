{ config, lib, ... }:
let
  fonts = {
    code = "\"Berkeley Maple NF\", \"Maple Mono NF CN\", ui-monospace, monospace";
    content = "\"Atkinson Hyperlegible Next\", -apple-system, sans-serif";
    ui = "\"Atkinson Hyperlegible Next\", -apple-system, sans-serif";
  };
in
{
  programs.codex = lib.modules.mkIf config.euvlok.home.codex.enable {
    configDir = "${config.xdg.config.directory}/codex";
    settings = {
      desktop = {
        git-branch-prefix = "ashuramaruzxc";
        appearanceDarkChromeTheme.fonts = fonts;
        appearanceLightChromeTheme.fonts = fonts;
      };
      apps = lib.modules.mkIf config.euvlok.home.codex.desktop.enable {
        connector_76869538009648d5b282a4bb21c3d157.enabled = true; # GitHub
      };
    };
  };
}
