{
  pkgs,
  lib,
  config,
  ...
}:
let
  inherit (pkgs.stdenvNoCC.hostPlatform) isLinux;
  inherit (pkgs.unstable) yaziPlugins;
in
{
  imports = [ ./settings.nix ];

  options.euvlok.home.yazi.enable = lib.options.mkEnableOption "Yazi";

  config = lib.modules.mkIf config.euvlok.home.yazi.enable {
    home.packages =
      (lib.attrsets.attrValues { inherit (pkgs) mediainfo exiftool; })
      ++ lib.lists.optionals isLinux [
        pkgs.wl-clipboard
        pkgs.xclip
      ];
    programs.yazi = {
      enable = true;
      package = pkgs.unstable.yazi;
      shellWrapperName = "yy";
      plugins = {
        inherit (yaziPlugins) diff smart-enter smart-paste;
        full-border = {
          package = yaziPlugins.full-border;
          setup = true;
        };
        system-clipboard = ./system/clipboard;
      }
      // lib.attrsets.optionalAttrs config.programs.git.enable {
        git = {
          package = yaziPlugins.git;
          setup = true;
          settings.order = 1500;
        };
      }
      // lib.attrsets.optionalAttrs config.programs.starship.enable {
        starship = {
          package = yaziPlugins.starship;
          setup = true;
        };
      };
    };
  };
}
