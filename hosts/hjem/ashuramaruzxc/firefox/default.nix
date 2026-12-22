{
  euvlokData,
  pkgs,
  lib,
  ...
}:
let
  searchCatalog = lib.trivial.importTOML (euvlokData + "/firefox/ashuramaruzxc/search.toml");
  search = {
    force = true;
    order = lib.modules.mkForce searchCatalog.order;
    inherit (searchCatalog) engines;
  };
  settings = {
    "extensions.webextensions.restrictedDomains" =
      lib.strings.concatStringsSep "," restrictedDomainsList;
    "dom.webgpu.enabled" = true;
    "gfx.webrender.all" = true;
    "media.av1.enabled" = true;
  };
  zenSettings = settings // {
    "zen.urlbar.replace-newtab" = false;
    "font.name.sans-serif.x-western" = "Atkinson Hyperlegible Next";
    "font.name.monospace.x-western" = "Berkeley Maple NF";
  };

  restrictedDomainsList = lib.trivial.importJSON (
    euvlokData + "/firefox/ashuramaruzxc/restrictions.json"
  );

  inherit (pkgs.callPackage ../../../../lib/firefox/addons.nix { })
    buildFirefoxXpiAddon
    toTweezleExtension
    ;
  sharedExtensions = pkgs.callPackage ../../../../modules/hjem/gui/firefox/extensions.nix {
    inherit buildFirefoxXpiAddon euvlokData;
  };
  defaultExtensionsList = lib.lists.map toTweezleExtension (
    lib.lists.filter lib.attrsets.isDerivation (
      lib.attrsets.attrValues (
        (pkgs.callPackage ./extensions.nix { inherit buildFirefoxXpiAddon euvlokData; })
        // {
          inherit (sharedExtensions) "magnolia@12.34";
        }
      )
    )
  );
in
{

  euvlok.home.firefox = {
    floorp.extraExtensions = defaultExtensionsList;
    zen-browser.extraExtensions = defaultExtensionsList;
    acceptedLanguages = [
      "en-US"
      "en"
      "pl"
      "uk"
      "ru"
      "ja"
      "fr"
    ];
    languagePacks = [
      "en-US"
      "en-GB"
      "en-CA"
      "pl"
      "uk"
      "ru"
      "ja"
      "fr"
    ];
  };

  programs.floorp = {
    profiles.default = {
      inherit search settings;
    };
    profiles.backup = {
      id = 1;
      inherit search settings;
    };
    nativeMessagingHosts."org.keepassxc.keepassxc_browser" =
      lib.mkIf pkgs.stdenvNoCC.hostPlatform.isLinux pkgs.keepassxc;
  };
  programs.zen-browser = {
    profiles.default = {
      settings = zenSettings;
      inherit search;
    };
    profiles.backup = {
      id = 1;
      settings = zenSettings;
      inherit search;
    };
    nativeMessagingHosts."org.keepassxc.keepassxc_browser" = lib.mkIf (
      pkgs.stdenvNoCC.hostPlatform.isLinux && pkgs.stdenvNoCC.hostPlatform.isx86_64
    ) pkgs.keepassxc;
  };
}
