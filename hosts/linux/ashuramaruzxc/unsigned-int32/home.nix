{
  aiModule,
  animeCursorsPackage,
  catppuccinModule,
  codexDesktopModule,
  homeManagerModule,
  personalModule,
  sharedModule,
}:
{
  lib,
  pkgs,
  ...
}:
let
  homePackages = import ../shared/home/packages.nix { inherit pkgs lib; };
  cursorPackage = animeCursorsPackage pkgs;
  cursorModule = lib.modules.importApply ../shared/home/cursor.nix {
    inherit cursorPackage;
    cursorName = cursorPackage.themeName;
    iconPackage = pkgs.kdePackages.breeze-icons;
  };

  baseImports = [
    { home.stateVersion = "26.11"; }
    catppuccinModule
  ];

  ashuramaruHmConfig = [
    personalModule
    aiModule
    codexDesktopModule
    ../../../hm/ashuramaruzxc/graphics.nix
    ../../../hm/ashuramaruzxc/workstation.nix
    (
      { config, ... }:
      {
        programs = {
          ai = {
            omp.enable = true;
            farstep = {
              enable = true;
              desktop.enable = true;
            };
          };
          codexDesktopLinux = {
            enable = true;
            computerUseUi.enable = true;
            remoteMobileControl.enable = true;
            linuxFeatures = [
              "appshots"
              "codex-micro"
              "pet-overlay"
              "tray-usage"
              "ui-tweaks"
              "read-aloud"
            ];
            cliPackage = config.euvlok.home.codex.package;
          };
        };
        euvlok.home = {
          antigravity-cli.enable = true;
          claude-code.enable = true;
          codex.enable = true;
          nixcord.enable = true;
        };
      }
    )
  ];

  allPackages =
    homePackages.mkPackages [
      "important"
      "multimedia"
      "productivity"
      "social"
      "networking"
      "audio"
      "gaming"
      "development"
      "jetbrains"
    ]
    ++ [
      pkgs.piper
      pkgs.euro-office-desktopeditors
    ];
in
{
  imports = [ homeManagerModule ];

  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    backupFileExtension = "bak";
    overwriteBackup = true;
    sharedModules = [ sharedModule ];
  };

  home-manager.users.ashuramaru = {
    imports =
      baseImports
      ++ [
        {
          sops = {
            defaultSopsFile = ../../../../secrets/ashuramaruzxc_shared.yaml;
            secrets = {
              context7_api_key = { };
              gitlab_simsoft = { };
              forjego_tenjin = { };
            };
          };
        }
      ]
      ++ ashuramaruHmConfig
      ++ [
        { home.packages = allPackages; }
        cursorModule
        {
          services.easyeffects = {
            enable = true;
            package = pkgs.easyeffects.override { qt6 = pkgs.kdePackages; };
          };
        }
      ];
  };
}
