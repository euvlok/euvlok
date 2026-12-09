{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit (import ./lib.nix) mkSettingsDefaults;
  inherit (import ./codex/lib.nix) codexLib;

  codexCfg = config.catppuccin.codex;
  agyCfg = config.catppuccin.antigravity-cli;
  inherit (codexLib { inherit config lib pkgs; }) configDir;
  darkFlavor = if codexCfg.flavor == "latte" then "frappe" else codexCfg.flavor;
  palette = lib.trivial.importJSON "${config.catppuccin.sources.palette}/palette.json";
  flavors = [
    "latte"
    "frappe"
    "macchiato"
    "mocha"
  ];
  accents = [
    "rosewater"
    "flamingo"
    "pink"
    "mauve"
    "red"
    "maroon"
    "peach"
    "yellow"
    "green"
    "teal"
    "sky"
    "sapphire"
    "blue"
    "lavender"
  ];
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

  agyColors = palette.${agyCfg.flavor}.colors;
in
{
  options.catppuccin = {
    codex = {
      enable = lib.options.mkEnableOption "Catppuccin for Codex" // {
        default = config.catppuccin.autoEnable;
        defaultText = lib.options.literalExpression "config.catppuccin.autoEnable";
      };
      flavor = lib.options.mkOption {
        type = lib.types.enum flavors;
        default = config.catppuccin.flavor;
        defaultText = lib.options.literalExpression "config.catppuccin.flavor";
        description = "Catppuccin flavor for Codex";
      };
    };

    antigravity-cli = {
      enable = lib.options.mkEnableOption "Catppuccin for Antigravity CLI" // {
        default = config.catppuccin.autoEnable;
        defaultText = lib.options.literalExpression "config.catppuccin.autoEnable";
      };
      flavor = lib.options.mkOption {
        type = lib.types.enum flavors;
        default = config.catppuccin.flavor;
        defaultText = lib.options.literalExpression "config.catppuccin.flavor";
        description = "Catppuccin flavor for Antigravity CLI";
      };
      accent = lib.options.mkOption {
        type = lib.types.enum accents;
        default = config.catppuccin.accent;
        defaultText = lib.options.literalExpression "config.catppuccin.accent";
        description = "Catppuccin accent for Antigravity CLI";
      };
    };
  };

  config = lib.modules.mkMerge (
    [
      (lib.modules.mkIf (config.catppuccin.enable && codexCfg.enable && config.programs.codex.enable) {
        home.file = lib.attrsets.mapAttrs' (
          _:
          { flavor, ... }:
          lib.attrsets.nameValuePair "${configDir}/themes/catppuccin-${flavor}.tmTheme" {
            source = "${config.catppuccin.sources.bat}/Catppuccin ${lib.strings.toSentenceCase flavor}.tmTheme";
          }
        ) appearances;
        programs.codex.settings = mkSettingsDefaults lib {
          tui.theme = "catppuccin-${codexCfg.flavor}";
          desktop = lib.attrsets.concatMapAttrs (
            appearance:
            { flavor, contrast }:
            {
              "appearance${appearance}CodeThemeId" = "catppuccin-${flavor}";
              "appearance${appearance}ChromeTheme" = desktopTheme palette.${flavor}.colors contrast;
            }
          ) appearances;
        };
      })
      (lib.modules.mkIf
        (config.catppuccin.enable && agyCfg.enable && config.programs.antigravity-cli.enable)
        {
          # Antigravity CLI only supports hardcoded built-in TUI schemes; pick the
          # closest truecolor scheme so SSH + Zellij sessions do not rely on OSC 11
          # or outer ANSI palettes
          programs.antigravity-cli.settings.colorScheme = lib.modules.mkDefault (
            if agyCfg.flavor == "latte" then "light" else "tokyo night"
          );
        }
      )
    ]
    ++ lib.lists.optional (options ? euvlok.home.antigravity-cli) (
      lib.modules.mkIf
        (config.catppuccin.enable && agyCfg.enable && config.programs.antigravity-cli.enable)
        {
          euvlok.home.antigravity-cli.statusLine.palette = mkSettingsDefaults lib {
            accent = agyColors.${agyCfg.accent}.hex;
            effort = agyColors.mauve.hex;
            project = agyColors.blue.hex;
            branch = agyColors.teal.hex;
            cost = agyColors.mauve.hex;
            ok = agyColors.green.hex;
            warn = agyColors.yellow.hex;
            crit = agyColors.red.hex;
            mode = agyColors.sapphire.hex;
            dim = agyColors.subtext0.hex;
            separator = agyColors.overlay0.hex;
          };
        }
    )
  );
}
