{
  avatarId,
  fallbackName,
  raycast,
}:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  homeApps = "${config.directory}/Applications/Nix User Apps";
  cfg = config.programs.raycast;
  wantedAppAliases = [
    {
      names = [
        "Zen Browser (Twilight)"
        "Zen Browser"
        "Zen"
      ];
      alias = "firefox";
      fallbackPath = "${homeApps}/Zen Browser (Twilight).app";
    }
    {
      names = [ "Helium" ];
      alias = "chrome";
      fallbackPath = "${homeApps}/Helium.app";
    }
    {
      names = [ "Ghostty" ];
      alias = "terminal";
    }
    {
      names = [ "IINA" ];
      alias = "video";
    }
    {
      names = [
        "qbittorrent"
        "qBittorrent"
      ];
      alias = "torrent";
    }
    {
      names = [ "Shottr" ];
      alias = "screenshot";
    }
  ];
in
{
  imports = [
    (raycast + "/nix/modules/common.nix")
    (import ../../../slop.nix).hjem.raycast
  ];

  packages = lib.mkIf cfg.enable [ cfg.package ];
  euvlok.home.activation = lib.mkIf (cfg.enable && cfg.configuration.enable) ''
    ${pkgs.callPackage (raycast + "/nix/activation.nix") { inherit cfg; }}
  '';

  programs.raycast = {
    enable = true;
    package = raycast.packages.${pkgs.stdenv.hostPlatform.system}.raycast;
    configuration.settings = {
      profile = {
        fallbackUser = {
          id = avatarId;
          name = fallbackName;
        };
        currentUserPatch = {
          has_pro_features = true;
          organizations = [ ];
        };
        avatarUrl = "https://avatars.githubusercontent.com/u/${avatarId}?v=4";
      };
      appAliases = wantedAppAliases;
      clipboardHistoryDuration = "unlimited";
      commandAliases = [
        {
          id = "c:r:clipboard-history::-::history";
          extensionId = "e:r:clipboard-history";
          alias = "clip";
          enabled = true;
        }
      ];
    };
  };
}
