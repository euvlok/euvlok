{ euvlokInputs }:
{
  config,
  euvlokData,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.euvlok.home.firefox;
  unbrandedFirefox = pkgs.callPackage ../../../../lib/firefox/unbranded { };
  addons = pkgs.callPackage ../../../../lib/firefox/addons.nix { };
  extensionType = lib.types.submodule {
    freeformType = (pkgs.formats.json { }).type;
    options.id = lib.options.mkOption {
      type = lib.types.nonEmptyStr;
      description = "The Firefox add-on ID";
    };
  };
  browserNames = [
    "firefox"
    "floorp"
    "librewolf"
    "zen-browser"
  ];
  searchCatalog = lib.trivial.importTOML (euvlokData + "/firefox/shared/search.toml");
  nixIcon = "${pkgs.nixos-icons}/share/icons/hicolor/scalable/apps/nix-snowflake.svg";
  searchIcons = {
    "Home Manager".icon = nixIcon;
    "Nix Options".icon = nixIcon;
    "Nix Packages".icon = nixIcon;
  };
  default = {
    search = {
      force = true;
      default = config.euvlok.home.firefox.defaultSearchEngine;
      privateDefault = config.euvlok.home.firefox.defaultSearchEngine;
      inherit (searchCatalog) order;
      engines = lib.attrsets.recursiveUpdate searchCatalog.engines searchIcons;
    };
    isDefault = true;
    settings = {
      "browser.urlbar.suggest.calculator" = true;
      "browser.urlbar.update2.engineAliasRefresh" = true;
      "xpinstall.signatures.required" = false;
    }
    // lib.attrsets.optionalAttrs (config.euvlok.home.firefox.acceptedLanguages != [ ]) {
      "intl.accept_languages" =
        lib.strings.concatStringsSep "," config.euvlok.home.firefox.acceptedLanguages;
    };
  };
  policies = {
    DisableAppUpdate = true;
    DisableTelemetry = true;
    OfferToSaveLogins = false;
    OfferToSaveLoginsDefault = false;
    NoDefaultBookmarks = true;
    DisableFeedbackCommands = true;
    DisableFirefoxStudies = true;
    DisableMasterPasswordCreation = true;
    DisablePocket = true;
    DisableSetDesktopBackground = true;
  };
in
{
  imports = [
    (lib.modules.importApply ../tweezle.nix { inherit euvlokInputs; })
    ./profiles.nix
    (lib.modules.importApply ./zen-browser.nix { inherit euvlokInputs; })
    (lib.modules.importApply ./extension-policies.nix { inherit euvlokInputs; })
    ./tweezle.nix
  ];

  options.euvlok.home.firefox = {
    enable = lib.options.mkEnableOption "declarative Firefox-based browsers";
    extraExtensions = lib.options.mkOption {
      type = lib.types.listOf extensionType;
      default = [ ];
      description = "Additional Tweezle extension declarations for every enabled Firefox-family browser";
    };
    defaultSearchEngine = lib.options.mkOption {
      default = "google";
      description = "Search engine used by default in normal and private windows.";
      example = "kagi";
      type = lib.types.enum [
        "ddg"
        "google"
        "kagi"
      ];
    };
    acceptedLanguages = lib.options.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = [ ];
      description = "Ordered languages advertised by Firefox-based browsers to websites.";
    };
    languagePacks = lib.options.mkOption {
      type = lib.types.listOf lib.types.nonEmptyStr;
      default = [ ];
      description = "Firefox language-pack identifiers to install for each enabled browser.";
    };
  }
  // lib.attrsets.genAttrs browserNames (name: {
    enable =
      lib.options.mkEnableOption "declarative ${name}"
      // lib.attrsets.optionalAttrs (name == "firefox") {
        default = true;
      };
    extraExtensions = lib.options.mkOption {
      type = lib.types.listOf extensionType;
      default = [ ];
      description = "Additional Tweezle extension declarations for ${name}";
    };
    extensionConfigFile = lib.options.mkOption {
      type = lib.types.nullOr lib.types.pathInStore;
      readOnly = true;
      description = "Tweezle extension configuration rendered for ${name}";
    };
    policiesFile = lib.options.mkOption {
      type = lib.types.nullOr lib.types.pathInStore;
      readOnly = true;
      description = "Browser policies rendered by Tweezle for ${name}";
    };
  });

  config.euvlok.home.firefox.extraExtensions =
    lib.attrsets.mapAttrsToList (_: addons.toTweezleExtension)
      (
        import ./extensions.nix {
          inherit euvlokData lib;
          inherit (addons) buildFirefoxXpiAddon;
        }
      );

  config.programs =
    lib.attrsets.mapAttrs
      (
        name: package:
        lib.modules.mkIf
          (if name == "firefox" then cfg.enable && cfg.firefox.enable else cfg.${name}.enable)
          (
            {
              enable = true;
              profiles.default = default;
              inherit policies;
            }
            // lib.attrsets.optionalAttrs (name == "firefox" && pkgs.stdenv.hostPlatform.isDarwin) {
              darwinDefaultsId = "org.mozilla.nightlyunofficial";
              configPath = "Library/Application Support/Firefox";
            }
            // lib.attrsets.optionalAttrs (package != null) {
              package =
                if pkgs.stdenv.hostPlatform.isDarwin && name == "firefox" then
                  package
                else
                  package.override (
                    old:
                    lib.optionalAttrs (name == "firefox") {
                      appDataDir = "${config.directory}/${config.programs.firefox.configPath}";
                    }
                    // {
                      extraPoliciesFiles = (old.extraPoliciesFiles or [ ]) ++ [ cfg.${name}.policiesFile ];
                      nativeMessagingHosts =
                        (old.nativeMessagingHosts or [ ]) ++ lib.attrValues config.programs.${name}.nativeMessagingHosts;
                    }
                  );
            }
          )
      )
      {
        inherit (pkgs) librewolf;
        firefox =
          if pkgs.stdenv.hostPlatform.isDarwin then
            unbrandedFirefox
          else
            pkgs.wrapFirefox unbrandedFirefox {
              pname = "firefox-unbranded";
              hasMozSystemDirPatch = false;
            };
        floorp = pkgs.wrapFirefox (pkgs.callPackage ../../../../packages/floorp { }) {
          pname = "floorp-bin";
          extraPolicies.DisableAppUpdate = true;
        };
        zen-browser = null;
      };
}
