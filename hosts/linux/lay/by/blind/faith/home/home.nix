{
  homeManagerModule,
  personalModule,
  sharedModule,
  spicetify,
  zenBrowserPackage,
}:
{
  pkgs,
  lib,
  ...
}:
let
  slopHomeManager = (import ../../../../../../../slop.nix).homeManager;
in
{
  imports = [ homeManagerModule ];

  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    sharedModules = [
      sharedModule
      personalModule
    ];
  };

  home-manager.users.hushh = {
    imports = [
      {
        home.stateVersion = "25.05";
        home.sessionVariables = {
          DEFAULT_BROWSER = lib.meta.getExe zenBrowserPackage;
          SHELL = "fish";
          TERM = "alacritty";
        };
      }
    ]
    ++ [
      {
        programs.mangohud.enable = true;
        programs.mangohud.settings = {
          fps_limit = 200;
          no_display = true;
        };
        programs.antigravity = {
          enable = true;
          package = pkgs.antigravity-ide-fhs;
        };
        fonts.fontconfig.enable = true;
        home.pointerCursor.enable = true;
        xsession.numlock.enable = true;
      }
    ]
    ++ [
      ./packages.nix
      slopHomeManager.antigravity-cli
      slopHomeManager.codex
      {
        home.shell.enableShellIntegration = true;
        programs.fastfetch.enable = true;
        programs.bash.enable = true;
        programs.fish.enable = true;
        programs.mpv.enable = true;
        euvlok.home = {
          firefox.zen-browser.enable = true;
          firefox.defaultSearchEngine = "ddg";
          mitos.enable = true;
          hyprland.enable = true;
          nixcord.enable = true;
        };
      }
    ]
    ++ [
      spicetify.homeManagerModules.default
      {
        programs.spicetify.enable = true;
        programs.spicetify.enabledExtensions = lib.attrsets.attrValues {
          inherit (spicetify.legacyPackages.${pkgs.stdenvNoCC.hostPlatform.system}.extensions)
            adblock
            beautifulLyrics # Apple Music like Lyrics
            copyLyrics
            fullAlbumDate
            popupLyrics # Popup window with the current song's lyrics scrolling across it
            shuffle # Shuffle properly, using Fisher-Yates with zero bias
            ;
        };
      }
    ];
  };
}
