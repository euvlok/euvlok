{ enabledLanguages }:
{
  lib,
  config,
  ...
}:
{
  config = lib.modules.mkIf (config.euvlok.home.mitos.enable or false) {
    euvlok.home.mitos.languages = lib.modules.mkMerge (
      lib.lists.map (def: {
        language-server = def.mitos.languageServers;
        language = def.mitos.languages;
      }) enabledLanguages
    );
  };
}
