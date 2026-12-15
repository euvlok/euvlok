{
  config,
  lib,
  options,
  ...
}:
let
  inherit (import ../lib.nix) mkSettingsDefaults;
  cfg = config.catppuccin.antigravity-cli;
  palette = lib.trivial.importJSON "${config.catppuccin.sources.palette}/palette.json";
  colors = palette.${cfg.flavor}.colors;
in
{
  imports = [ ./hub-theme.nix ];

  options.catppuccin.antigravity-cli = {
    enable = lib.options.mkEnableOption "Catppuccin for Antigravity CLI" // {
      default = config.catppuccin.autoEnable;
      defaultText = lib.options.literalExpression "config.catppuccin.autoEnable";
    };
    flavor = lib.options.mkOption {
      inherit (options.catppuccin.flavor) type;
      default = config.catppuccin.flavor;
      defaultText = lib.options.literalExpression "config.catppuccin.flavor";
      description = "Catppuccin flavor for Antigravity CLI";
    };
    accent = lib.options.mkOption {
      inherit (options.catppuccin.accent) type;
      default = config.catppuccin.accent;
      defaultText = lib.options.literalExpression "config.catppuccin.accent";
      description = "Catppuccin accent for Antigravity CLI";
    };
  };

  config = lib.optionalAttrs (options ? programs.antigravity-cli.settings) (
    lib.modules.mkIf (config.catppuccin.enable && cfg.enable && config.programs.antigravity-cli.enable)
      (
        {
          # Antigravity only supports built-in schemes; use truecolor rather than
          # depending on OSC 11 or the outer ANSI palette in SSH or Zellij
          programs.antigravity-cli.settings.colorScheme = lib.modules.mkDefault (
            if cfg.flavor == "latte" then "light" else "tokyo night"
          );
        }
        // lib.attrsets.optionalAttrs (options ? euvlok.home.antigravity-cli) {
          euvlok.home.antigravity-cli.statusLine.palette = mkSettingsDefaults lib {
            accent = colors.${cfg.accent}.hex;
            effort = colors.mauve.hex;
            project = colors.blue.hex;
            branch = colors.teal.hex;
            cost = colors.mauve.hex;
            ok = colors.green.hex;
            warn = colors.yellow.hex;
            crit = colors.red.hex;
            mode = colors.sapphire.hex;
            dim = colors.subtext0.hex;
            separator = colors.overlay0.hex;
          };
        }
      )
  );
}
