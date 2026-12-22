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
  active = cfg.enable && phoenix.enable && phoenix.clientMod == "sunbird";
  render = pkgs.writers.writePython3 "sunbird-theme" { } ./theme.py;
in
{
  imports = [ ../../shared/nixcord.nix ];

  programs.nixcord = lib.modules.mkMerge [
    (lib.modules.mkIf active {
      discord.phoenix.sunbird.userPlugins.fonts = ./fonts.js;
      config.plugins.sunbird.fonts.enable = true;
    })
    (lib.modules.mkIf (active && config.catppuccin.enable && config.catppuccin.autoEnable) {
      discord.phoenix.sunbird.themes.catppuccin =
        pkgs.runCommand "catppuccin-${flavor}-${accent}.theme.json" { }
          ''
            ${render} ${sources.palette}/palette.json ${./tokens.txt} ${flavor} ${accent} > "$out"
          '';
      config.plugins.sunbird.desktop-themes = {
        enable = lib.modules.mkDefault true;
        theme = lib.modules.mkDefault "file:catppuccin.theme.json";
      };
    })
  ];
}
