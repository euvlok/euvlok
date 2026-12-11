{ euvlokInputs }:
{
  pkgs,
  lib,
  config,
  euvlokData,
  ...
}:
let
  cfg = config.euvlok.home.chromium;
  isDarwin = pkgs.stdenvNoCC.hostPlatform.isDarwin;
  isLinux = pkgs.stdenvNoCC.hostPlatform.isLinux;

  chromiumFeatures = [
    "ForceEnableWebGpuInterop"
    "ReduceOpsTaskSplitting"
    "TouchpadOverscrollHistoryNavigation"
  ]
  ++ lib.lists.optionals isLinux [
    "VaapiVideoDecoder"
    "VaapiVideoEncoder"
  ]
  ++ lib.lists.optionals (cfg.browser == "helium-browser") [
    "BrowsingTopics"
    "InterestGroupStorage"
  ];

  chromiumDisabledFeatures = lib.lists.optionals (cfg.browser == "helium-browser") [
    "ExtensionManifestV2Unsupported"
    "ExtensionManifestV2Disabled"
  ];

  # Keep package and launcher/profile identity together for each browser
  browsers = {
    brave = {
      package = pkgs.brave;
      executable = "brave";
      profileRoot = "BraveSoftware/Brave-Browser";
      macos = {
        app_dir = "/Applications/Brave Browser.app";
        launcher_path = "Contents/MacOS/Brave Browser";
      };
    };
    chromium = {
      package = pkgs.chromium.override { enableWideVine = true; };
      executable = "chromium";
      profileRoot = if isDarwin then "Chromium" else "chromium";
      macos = {
        app_dir = "/Applications/Chromium.app";
        launcher_path = "Contents/MacOS/Chromium";
      };
    };
    google-chrome = {
      package = pkgs.google-chrome;
      executable = "google-chrome-stable";
      profileRoot = if isDarwin then "Google/Chrome" else "google-chrome";
      macos = {
        app_dir = "/Applications/Google Chrome.app";
        launcher_path = "Contents/MacOS/Google Chrome";
      };
    };
    helium-browser =
      let
        package = pkgs.eupkgs.helium-browser;
      in
      {
        inherit package;
        executable = "helium-browser";
        profileRoot = "net.imput.helium";
        macos = {
          app_dir = "${package}/Applications/Helium.app";
          launcher_path = "Contents/MacOS/Helium";
        };
      };
    ungoogled-chromium = {
      package = pkgs.ungoogled-chromium;
      executable = "chromium";
      profileRoot = if isDarwin then "Chromium" else "chromium";
      macos = {
        app_dir = "/Applications/Chromium.app";
        launcher_path = "Contents/MacOS/Chromium";
      };
    };
  };
  browser = browsers.${cfg.browser};

  chromiumCommandLineArgs = lib.cli.toCommandLineGNU { } {
    enable-logging = "stderr";
    enable-features = lib.strings.concatStringsSep "," chromiumFeatures;
    disable-features =
      if chromiumDisabledFeatures == [ ] then
        null
      else
        lib.strings.concatStringsSep "," chromiumDisabledFeatures;
    ignore-gpu-blocklist = isLinux;
    enable-wayland-ime = isLinux;
    wayland-text-input-version = if isLinux then 3 else null;
  };

  extensionType = lib.types.submodule {
    freeformType = (pkgs.formats.json { }).type;
    options.id = lib.options.mkOption {
      type = lib.types.strMatching "[a-p]{32}";
      description = "The Chromium extension ID, consisting of 32 letters from a to p.";
    };
  };

  package =
    if isLinux then
      browser.package.override {
        commandLineArgs = lib.concatStringsSep " " chromiumCommandLineArgs;
      }
    else
      browser.package;

  browserSettings = {
    name = cfg.browser;
    executable_name = browser.executable;
    flags = chromiumCommandLineArgs;
  }
  // lib.attrsets.optionalAttrs isLinux {
    linux = {
      app_dir = "${package}/bin";
      launcher_name = browser.executable;
    };

    paths.linux = {
      profile_dir = "\${config_home}/${browser.profileRoot}/Default";
      external_extension_dirs = [ "\${config_home}/${browser.profileRoot}/External Extensions" ];
    };
  }
  // lib.attrsets.optionalAttrs isDarwin {
    inherit (browser) macos;

    paths.macos = {
      profile_dir = "\${home}/Library/Application Support/${browser.profileRoot}/Default";
      external_extension_dirs = [
        "\${home}/Library/Application Support/${browser.profileRoot}/External Extensions"
      ];
    };
  };

  extensionCatalog = lib.attrsets.zipAttrsWith (_: lib.lists.concatLists) [
    (import ./extensions.nix { inherit config euvlokData lib; })
    cfg.extraExtensions
  ];

  # Helium bundles uBlock Origin and supports Kagi natively
  heliumExtensionIds = [
    "cjpalhdlnbpafiamejdnhcphjbkeiagm"
    "cdglnehniifkbagbbombnjghhcihifij"
  ];
  managedExtensions = lib.attrsets.mapAttrs (
    _: extensions:
    lib.lists.filter (
      extension: cfg.browser != "helium-browser" || !(lib.lists.elem extension.id heliumExtensionIds)
    ) extensions
  ) extensionCatalog;
in
{
  options.euvlok.home.chromium = {
    enable = lib.options.mkEnableOption "Chromium-based browsers";

    browser = lib.options.mkOption {
      type = lib.types.enum (lib.attrsets.attrNames browsers);
      default = "ungoogled-chromium";
      description = "The browser package to use.";
    };

    extraExtensions = lib.options.mkOption {
      type = lib.types.attrsWith {
        placeholder = "source";
        elemType = lib.types.listOf extensionType;
      };
      default = { };
      description = "Extra Tweezle extension catalog entries to append to the base catalog.";
      example = lib.options.literalExpression ''
        {
          chrome_store = [
            {
              id = "nngceckbapebfimnlniiiahkandclblb";
              name = "Bitwarden";
            }
          ];
        }
      '';
    };
  };

  imports = [ (lib.modules.importApply ../tweezle.nix { inherit euvlokInputs; }) ];

  config = lib.modules.mkIf cfg.enable {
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
    assertions = [
      {
        assertion = isLinux || isDarwin;
        message = "euvlok.home.chromium is only available on Linux and macOS";
      }
    ];
    xdg.config.files = lib.mkIf isLinux (
      lib.genAttrs'
        [
          pkgs.hunspellDictsChromium.en_US
          pkgs.hunspellDictsChromium.de_DE
          pkgs.hunspellDictsChromium.fr_FR
        ]
        (
          dict:
          lib.nameValuePair "${browser.profileRoot}/Dictionaries/${dict.passthru.dictFileName}" {
            source = dict;
          }
        )
    );

    programs.tweezle = {
      enable = true;
      configurations.chromium.chromium = browserSettings // {
        extensions = managedExtensions // {
          chrome_store_update_url = "https://clients2.google.com/service/update2/crx";
        };
      };
    };

    packages = [ package ];
  };
}
