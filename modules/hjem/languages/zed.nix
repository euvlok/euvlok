{ enabledLanguages }:
{
  lib,
  config,
  ...
}:
{
  config = lib.modules.mkIf (config.euvlok.home.zed-editor.enable or false) {
    programs.zed-editor = {
      extensions =
        lib.lists.optional (config.rum.programs.fish.enable or false) "fish"
        ++ lib.lists.concatMap (def: def.zed.extensions) enabledLanguages;
      extraPackages = config.euvlok.home.languagePackages;
      userSettings = lib.modules.mkMerge (
        lib.lists.map (def: {
          inherit (def.zed) languages lsp;
        }) enabledLanguages
      );
    };
  };
}
