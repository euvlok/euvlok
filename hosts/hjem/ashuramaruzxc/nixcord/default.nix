{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.catppuccin) accent flavor sources;
  cfg = config.programs.nixcord;
  phoenix = cfg.discord.phoenix;
  active = cfg.enable && phoenix.enable && phoenix.sunbird.enable;
  render = pkgs.writers.writePython3 "sunbird-theme" { } ./theme.py;
in
{
  imports = [ ../../shared/nixcord.nix ];

  programs.nixcord.discord.phoenix.sunbird.config =
    lib.modules.mkIf (active && config.catppuccin.enable && config.catppuccin.autoEnable)
      {
        themes.catppuccin = pkgs.runCommand "catppuccin-${flavor}-${accent}.theme.json" { } ''
          ${render} ${sources.palette}/palette.json ${./tokens.txt} ${flavor} ${accent} > "$out"
        '';
        plugins.desktop-themes = {
          enable = lib.modules.mkDefault true;
          theme = lib.modules.mkDefault "file:catppuccin.theme.json";
        };
      };
}
