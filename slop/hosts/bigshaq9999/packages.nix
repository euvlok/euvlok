{
  config,
  lib,
  pkgs,
}:
lib.lists.optional (!config.programs.antigravity-cli.enable) pkgs.antigravity-cli
