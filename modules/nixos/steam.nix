{
  lib,
  config,
  pkgs,
  ...
}:
{
  options.euvlok.nixos.steam.enable = lib.options.mkEnableOption "Steam";

  config = lib.modules.mkIf config.euvlok.nixos.steam.enable {
    # nixpkgs.config replaces lists, so preserve host-specific exceptions while
    # allowing the NW.js runtime required by games using its bundled Chromium
    nixpkgs.config.allowInsecurePredicate =
      pkg:
      lib.lists.elem (pkg.name or "${pkg.pname}-${pkg.version}") (
        [ "nwjs-0.102.1" ] ++ (config.nixpkgs.config.permittedInsecurePackages or [ ])
      );

    nixpkgs.overlays = [
      (_: super: { bottles = super.bottles.override { removeWarningPopup = true; }; })
    ];

    programs = {
      steam = {
        enable = true;
        # for remote play to properly work on wayland devices it needs to have -pipewire flag will later just override remotePlay option to do that
        package = lib.modules.mkIf config.services.pipewire.enable (
          lib.modules.mkDefault (pkgs.steamWithMillennium.override { extraArgs = "-pipewire"; })
        );
        extest.enable = true;
        protontricks.enable = true;
        remotePlay.openFirewall = true;
        localNetworkGameTransfers.openFirewall = true;
        extraCompatPackages = lib.attrsets.attrValues {
          inherit (pkgs) steamtinkerlaunch; # steamtinkerlaunch changed their shit so libgl just doesnt wants to load
          inherit (pkgs.unstable) proton-ge-bin;
        };
        extraPackages = lib.attrsets.attrValues {
          inherit (pkgs)
            curl
            desktop-file-utils
            gamemode
            gamescope
            libkrb5
            libpng
            libpulseaudio
            libvorbis
            mangohud
            nwjs
            steamtinkerlaunch
            thcrap-steam-proton-wrapper
            vkbasalt
            yad
            ;
        };
        fontPackages = lib.attrsets.attrValues {
          inherit (pkgs) wqy_zenhei source-han-sans;
        };
      };
      gamemode = {
        enable = true;
        enableRenice = true;
        settings.custom.start = "${lib.meta.getExe pkgs.libnotify} 'GameMode started'";
        settings.custom.end = "${lib.meta.getExe pkgs.libnotify} 'GameMode ended'";
      };
      gamescope.enable = true;
      gamescope.capSysNice = true;
    };

    environment = {
      systemPackages =
        (lib.attrsets.attrValues {
          inherit (pkgs) scummvm inotify-tools;
          inherit (pkgs) winetricks protonplus;
          inherit (pkgs.wineWow64Packages) stagingFull;
        })
        ++ (lib.lists.optionals config.services.desktopManager.gnome.enable (
          lib.attrsets.attrValues { inherit (pkgs) adwsteamgtk; }
        ));
    };
  };
}
