{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  codexLib = import ./lib.nix;
  inherit (import ../lib.nix) mkSettingsDefaults;
  cfg = config.catppuccin.codex;
  inherit (codexLib { inherit config lib pkgs; }) configDir;
  darkFlavor = if cfg.flavor == "latte" then "frappe" else cfg.flavor;
  palette = lib.trivial.importJSON "${config.catppuccin.sources.palette}/palette.json";
  appearances = {
    Light = {
      flavor = "latte";
      contrast = 45;
    };
    Dark = {
      flavor = darkFlavor;
      contrast = 60;
    };
  };
  /**
    Build the desktop chrome theme from one Catppuccin palette

    # Inputs

    `colors`
    : Palette attrset with `hex` values for the configured accent, text,
      base, green, and red

    `contrast`
    : Integer contrast value for the appearance

    # Type
    ```
    desktopTheme :: AttrSet -> Int -> AttrSet
    ```

    # Examples
    :::{.example}
    ## `desktopTheme` usage example
    ```nix
    (desktopTheme palette.latte.colors 45).surface
    => "#eff1f5"
    ```
    :::
  */
  desktopTheme =
    colors: contrast:
    let
      accent = colors.${config.catppuccin.accent}.hex;
    in
    {
      inherit accent contrast;
      accentSource = "custom";
      ink = colors.text.hex;
      surface = colors.base.hex;
      opaqueWindows = false;
      semanticColors = {
        diffAdded = colors.green.hex;
        diffRemoved = colors.red.hex;
        skill = accent;
      };
    };
in
{
  options.catppuccin.codex = {
    enable = lib.options.mkEnableOption "Catppuccin for Codex" // {
      default = config.catppuccin.autoEnable;
      defaultText = lib.options.literalExpression "config.catppuccin.autoEnable";
    };
    flavor = lib.options.mkOption {
      type = options.catppuccin.flavor.type;
      default = config.catppuccin.flavor;
      defaultText = lib.options.literalExpression "config.catppuccin.flavor";
      description = "Catppuccin flavor for Codex";
    };
  };

  config = lib.optionalAttrs (options ? programs.codex.settings) (
    lib.modules.mkIf (config.catppuccin.enable && cfg.enable && config.programs.codex.enable) {
      files = lib.attrsets.mapAttrs' (
        _:
        { flavor, ... }:
        lib.attrsets.nameValuePair "themes/catppuccin-${flavor}.tmTheme" {
          relativeTo = configDir;
          source = "${config.catppuccin.sources.bat}/Catppuccin ${lib.strings.toSentenceCase flavor}.tmTheme";
        }
      ) appearances;
      programs.codex.settings = mkSettingsDefaults lib {
        tui.theme = "catppuccin-${cfg.flavor}";
        desktop = lib.attrsets.concatMapAttrs (
          appearance:
          { flavor, contrast }:
          {
            "appearance${appearance}CodeThemeId" = "catppuccin-${flavor}";
            "appearance${appearance}ChromeTheme" = desktopTheme palette.${flavor}.colors contrast;
          }
        ) appearances;
      };
    }
  );
}
