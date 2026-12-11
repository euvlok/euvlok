{
  config,
  lib,
  pkgs,
  options,
  ...
}:
let
  webFileIcons = import ./web-file-icons.nix { inherit lib pkgs; };
  addons = pkgs.callPackage ../../../lib/firefox-addons.nix { };
  firefoxColor = pkgs.fetchurl {
    url = "https://addons.mozilla.org/firefox/downloads/file/3643624/firefox_color-2.1.7.xpi";
    hash = "sha256-t/sHtniPcjPdYiPngOGJtMe5VsJcQEk8KNcCBJMkkpI=";
  };

  theme =
    import ./firefox-theme.nix
      {
        inherit lib;
        paletteSource = config.catppuccin.sources.palette;
      }
      {
        inherit (config.catppuccin) accent flavor;
      };

in
{
  config = lib.modules.mkIf config.catppuccin.enable (
    lib.modules.mkMerge [
      (lib.attrsets.optionalAttrs (lib.hasAttrByPath [ "euvlok" "home" "firefox" ] options) {
        euvlok.home.firefox.extraExtensions = [
          (addons.toTweezleExtension webFileIcons)
          {
            id = "FirefoxColor@mozilla.com";
            install_url = "file://${firefoxColor}";
            installation_mode = "normal_installed";
            updates_disabled = true;
          }
        ];
      })
      (lib.modules.mkMerge (
        lib.lists.map
          (
            name:
            let
              browser = config.programs.${name};
              profile = browser.profiles.default;
            in
            lib.modules.mkIf browser.enable {
              programs.${name}.profiles.default.settings."extensions.webextensions.ExtensionStorageIDB.enabled" =
                false;
              # Firefox Color uses local storage, which Tweezle's managed policies
              # cannot supply
              files."${browser.profilesPath}/${profile.path}/browser-extension-data/FirefoxColor@mozilla.com/storage.js" =
                {
                  clobber = true;
                  text = lib.strings.toJSON {
                    firstRunDone = true;
                    inherit theme;
                  };
                };
            }
          )
          (
            lib.filter (name: options.programs.${name} or null != null) [
              "firefox"
              "floorp"
              "librewolf"
            ]
          )
      ))
    ]
  );
}
