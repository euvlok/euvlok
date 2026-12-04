{
  config,
  euvlokData,
  lib,
}:
let
  catalog = lib.trivial.importJSON (euvlokData + "/chromium/shared/extensions.json");
  catppuccinThemeIds = {
    frappe = "olhelnoplefjdmncknfphenjclimckaf";
    latte = "jhjnalhegpceacdhbplhnakmkdliaddd";
    macchiato = "cmpdlhmnmjhihmcfnigoememnffkimlk";
    mocha = "bkkmolkhemgaeaeggcmfbghljjjoofoh";
  };
in
catalog
// {
  chrome_store =
    catalog.chrome_store
    ++ lib.lists.optional config.catppuccin.enable {
      id = "lnjaiaapbakfhlbjenjkhffcdpoompki";
      name = "Catppuccin for GitHub";
    }
    ++ lib.lists.optional (config.catppuccin.enable && config.catppuccin.chromium.enable) {
      id = catppuccinThemeIds.${config.catppuccin.chromium.flavor};
      name = "Catppuccin ${config.catppuccin.chromium.flavor} theme";
    };
}
