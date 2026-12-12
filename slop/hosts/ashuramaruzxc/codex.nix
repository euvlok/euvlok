{ config, lib, ... }:
{
  programs.codex = lib.modules.mkIf config.euvlok.home.codex.enable {
    configDir = "${config.xdg.config.directory}/codex";
    settings = {
      desktop.git-branch-prefix = "ashuramaruzxc";
      apps = lib.modules.mkIf config.euvlok.home.codex.desktop.enable {
        connector_76869538009648d5b282a4bb21c3d157.enabled = true; # GitHub
      };
    };
  };

  rum.programs.ghostty.settings.font-family =
    lib.modules.mkIf config.euvlok.home.codex.enable "Hack Nerd Font Mono";
}
