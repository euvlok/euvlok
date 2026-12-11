{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.rum.programs.yazi;
  setup = {
    full-border = "";
  }
  // lib.optionalAttrs (config.rum.programs.git.enable or false) { git = "{ order = 1500 }"; }
  // lib.optionalAttrs (config.rum.programs.starship.enable or false) { starship = ""; };
  plugins = {
    inherit (pkgs.unstable.yaziPlugins) diff smart-enter smart-paste;
    system-clipboard = ./system-clipboard.yazi;
  }
  // lib.mapAttrs (name: _: pkgs.unstable.yaziPlugins.${name}) setup;
in
{
  imports = [ ./settings.nix ];
  config = lib.modules.mkIf cfg.enable {
    rum.programs.yazi.package = lib.modules.mkDefault pkgs.unstable.yazi;
    packages = [
      pkgs.mediainfo
      pkgs.exiftool
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      pkgs.wl-clipboard
      pkgs.xclip
    ];
    xdg.config.files =
      lib.mapAttrs' (
        name: source: lib.nameValuePair "yazi/plugins/${name}.yazi" { inherit source; }
      ) plugins
      // {
        "yazi/init.lua".text = lib.concatLines (
          lib.mapAttrsToList (name: args: ''require("${name}"):setup(${args})'') setup
        );
      };
  };
}
