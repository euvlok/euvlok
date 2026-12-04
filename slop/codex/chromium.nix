{ config, lib, ... }:
{
  config = lib.modules.mkIf config.euvlok.home.chromium.enable {
    euvlok.home.chromium.extraExtensions.chrome_store =
      lib.modules.mkIf
        (
          (config.euvlok.home.codex.enable or false)
          && (config.euvlok.home.codex.desktop.enable or false)
          && (config.euvlok.home.codex.desktop.helium.enable or false)
          && (config.programs.codex.settings.plugins."chrome@euvlok-chatgpt-bundled".enabled or false)
        )
        [
          {
            id = "hehggadaopoacecdllhhajmbjkdcmajg";
            name = "ChatGPT";
          }
        ];
  };
}
