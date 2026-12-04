{
  animeCursorsPackage,
  catppuccinModule,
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
  homePackages = import ../../shared/home/packages.nix { inherit pkgs lib; };
  cursorPackage = animeCursorsPackage pkgs;
  cursorModule = lib.modules.importApply ../../shared/home/cursor.nix {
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
    ../../../../hm/ashuramaruzxc/workstation.nix
  ];

  allPackages = homePackages.mkPackages [
    "important"
    "multimedia"
    "productivity"
    "social"
    "networking"
    "audio"
  ];
in
{
  imports = [ homeManagerModule ];

  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    backupFileExtension = "bak";
    sharedModules = [ sharedModule ];
  };

  home-manager.users.ashuramaru = {
    imports =
      baseImports
      ++ [
        { sops.defaultSopsFile = ../../../../../secrets/ashuramaruzxc/shared.yaml; }
      ]
      ++ ashuramaruHmConfig
      ++ [
        { home.packages = allPackages; }
        cursorModule
      ];
  };
}
