{
  lib,
  config,
  ...
}:
let
  enabledLanguages = lib.attrsets.filterAttrs (
    _: language: language.enable
  ) config.euvlok.home.languages;
in
{
  config = lib.modules.mkIf (config.euvlok.home.zed-editor.enable or false) {
    programs.zed-editor = {
      extensions =
        lib.lists.optional (config.rum.programs.fish.enable or false) "fish"
        ++ lib.lists.concatMap (def: def.zed.extensions or [ ]) (lib.attrsets.attrValues enabledLanguages);
      extraPackages = config.euvlok.home.languagePackages;
      userSettings = lib.modules.mkMerge (
        lib.attrsets.mapAttrsToList (_: def: {
          languages = def.zed.languages or { };
          lsp = def.zed.lsp or { };
        }) enabledLanguages
      );
    };
  };
}
