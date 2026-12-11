{
  hjemModule,
  personalModule,
  sharedModule,
  spicetify,
  stylix,
}:
{ lib, pkgs, ... }:
let
  slop = (import ../../../../slop.nix).hjem;
in
{
  imports = [ hjemModule ];

  programs.dconf.enable = true;
  security.pam.services.hyprlock = { };

  hjem.users.hushh =
    { config, ... }:
    {
      imports = [
        sharedModule
        personalModule
        ./home-packages.nix
        slop.antigravity-cli
        slop.codex
        spicetify.hjemModules.default
      ];
      _module.args.stylixInput = stylix;

      environment.sessionVariables = {
        DEFAULT_BROWSER = lib.meta.getExe config.programs.zen-browser.finalPackage;
        SHELL = "fish";
        TERM = "alacritty";
      };
      xdg.mime-apps.default-applications = {
        "text/html" = "zen-twilight.desktop";
        "x-scheme-handler/http" = "zen-twilight.desktop";
        "x-scheme-handler/https" = "zen-twilight.desktop";
      };

      packages = [ pkgs.antigravity-ide-fhs ];
      systemd.services.numlockx = {
        description = "NumLockX";
        after = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        wantedBy = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "oneshot";
          RemainAfterExit = true;
          ExecStart = lib.meta.getExe pkgs.numlockx;
        };
      };
      rum.programs.mpv.enable = true;
      rum.programs.fastfetch.enable = true;
      rum.programs.fish.enable = true;
      programs = {
        bash.enable = true;
        spicetify = {
          enable = true;
          enabledExtensions = lib.attrsets.attrValues {
            inherit (spicetify.legacyPackages.${pkgs.stdenvNoCC.hostPlatform.system}.extensions)
              adblock
              beautifulLyrics
              copyLyrics
              fullAlbumDate
              popupLyrics
              shuffle
              ;
          };
        };
      };
      euvlok.home = {
        firefox = {
          zen-browser.enable = true;
          defaultSearchEngine = "ddg";
        };
        mitos.enable = true;
        hyprland.enable = true;
        nixcord.enable = true;
      };
    };
}
