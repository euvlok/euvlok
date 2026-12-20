{
  animeCursorsPackage,
  catppuccinModule,
  codexDesktop,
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
  imports = [ hjemModule ];

  hjem.users.ashuramaru = {
    imports = [
      sharedModule
      catppuccinModule
      personalModule
      ../../../hjem/ashuramaruzxc/graphics.nix
      ../../../hjem/ashuramaruzxc/workstation.nix
      (lib.modules.importApply ../../../../slop/hosts/ashuramaruzxc/unsigned-int32.nix {
        inherit codexDesktop;
      })
      cursorModule
    ];
    euvlok.home.millennium.enable = true;
    euvlok.home.nixcord.enable = true;
    programs.nixcord.discord.electron.commandLineArgs = [
      "--enable-blink-features=MiddleClickAutoscroll"
    ];
    sops = {
      age.plugins = [ pkgs.age-plugin-fido2-hmac ];
      defaultSopsFile = ../../../../secrets/ashuramaruzxc/shared.yaml;
    };
    packages = allPackages ++ [ pkgs.easyeffects ];
    systemd.services.easyeffects = {
      description = "EasyEffects daemon";
      after = [
        "graphical-session.target"
        "pipewire.service"
      ];
      wants = [ "pipewire.service" ];
      partOf = [
        "graphical-session.target"
        "pipewire.service"
      ];
      wantedBy = [ "graphical-session.target" ];
      serviceConfig = {
        ExecStart = "${lib.meta.getExe pkgs.easyeffects} --hide-window --service-mode";
        ExecStop = "${lib.meta.getExe pkgs.easyeffects} --quit";
        KillMode = "mixed";
        Restart = "on-failure";
        RestartSec = 5;
        TimeoutStopSec = 10;
      };
    };
  };
}
