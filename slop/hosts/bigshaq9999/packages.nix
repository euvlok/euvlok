{
  config,
  lib,
  pkgs,
}:
lib.lists.optional (!config.euvlok.home.antigravity-cli.enable) pkgs.antigravity-cli
