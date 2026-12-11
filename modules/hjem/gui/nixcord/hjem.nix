{ nixcord }:
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  common = import (nixcord + /modules/lib/mkCommonConfig.nix) {
    inherit
      config
      lib
      options
      pkgs
      ;
  };
  inherit (common) cfg;
  scripts = common.mkActivationScripts (script: ''
    (
      ${script}
    )
  '');
in
{
  imports = [ (nixcord + /modules/common.nix) ];

  config = lib.mkIf cfg.enable {
    _module.args.clientPackages = nixcord.packages.${pkgs.stdenv.hostPlatform.system};
    programs.nixcord =
      lib.recursiveUpdate
        (common.mkConfigDirs cfg (
          if pkgs.stdenv.hostPlatform.isDarwin then
            "${config.directory}/Library/Application Support"
          else
            config.xdg.config.directory
        ))
        {
          user = lib.mkDefault config.user;
          homeDirectory = lib.mkDefault config.directory;
          xdgConfigHome = lib.mkDefault config.xdg.config.directory;
          finalPackage = common.packages.final;
          discord.phoenix.sunbird.pluginsDir = lib.mkIf pkgs.stdenv.hostPlatform.isLinux (
            lib.mkDefault "${config.xdg.data.directory}/discord-phoenix/sunbird/plugins"
          );
        };
    packages = common.packages.installed;
    files = lib.genAttrs' common.fileSpecs (
      spec:
      lib.nameValuePair (lib.removePrefix "${config.directory}/" spec.dest) (
        {
          source = spec.src;
        }
        // lib.optionalAttrs spec.writable {
          type = "copy";
          clobber = true;
          permissions = "0644";
        }
      )
    );
    euvlok.home.activation = lib.concatStringsSep "\n" (
      lib.optionals cfg.discord.enable [
        scripts.disableDiscordUpdates
        scripts.fixDiscordModules
      ]
      ++ lib.optional cfg.dorion.enable scripts.setupDorionVencordSettings
    );
  };
}
