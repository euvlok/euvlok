{
  animeCursorsPackage,
  catppuccinModule,
  hjemModule,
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
  imports = [ hjemModule ];

  hjem.users.ashuramaru = {
    imports = [
      sharedModule
      catppuccinModule
      personalModule
      ../../../hjem/ashuramaruzxc/workstation.nix
      cursorModule
    ];
    sops.defaultSopsFile = ../../../../secrets/ashuramaruzxc/shared.yaml;
    packages = allPackages;
  };
}
