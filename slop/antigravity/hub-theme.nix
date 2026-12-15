{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit (import ../lib.nix) mkSettingsDefaults writePython315;
  cfg = config.catppuccin.antigravity-hub;
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin isLinux;
  hasHubModule =
    lib.attrsets.hasAttrByPath [ "euvlok" "home" "antigravity-hub" ] options
    && lib.attrsets.hasAttrByPath [ "programs" "antigravity" "config" ] options;
  hubEnabled = config.euvlok.home.antigravity-hub.enable or false;
  hubPort = config.euvlok.home.antigravity-hub.remoteDebuggingPort or null;
  active = config.catppuccin.enable && cfg.enable && hubEnabled;
  cdpActive = active && cfg.cdpInjection.enable && hubPort != null;

  palette = lib.trivial.importJSON "${config.catppuccin.sources.palette}/palette.json";
  darkFlavor = if cfg.flavor == "latte" then "frappe" else cfg.flavor;
  darkColors = palette.${darkFlavor}.colors;
  lightColors = palette.latte.colors;

  /**
    Build Antigravity Hub's native `CustomThemeSeeds` entry from a Catppuccin
    palette.

    # Inputs

    `colors`
    : Catppuccin flavor color map containing `.hex` values

    `accent`
    : Catppuccin accent key (for example `"flamingo"` or `"mauve"`)

    `primaryForeground`
    : Palette key used for foreground text on the primary accent

    # Type
    ```
    mkSeeds :: AttrSet -> String -> String -> AttrSet
    ```

    # Examples
    :::{.example}
    ## Mocha with flamingo accent
    ```nix
    (mkSeeds palette.mocha.colors "flamingo" "crust").preset
    => "Catppuccin"
    ```
    :::
  */
  mkSeeds = colors: accent: primaryForeground: {
    preset = "Catppuccin";
    background = colors.base.hex;
    foregroundOverride = colors.text.hex;
    primary = colors.${accent}.hex;
    primaryForegroundOverride = colors.${primaryForeground}.hex;
    codeForegroundOverride = colors.pink.hex;
  };

  /**
    Render verified Antigravity Hub 2.40.0 CSS custom properties for one
    Catppuccin flavor.

    Overrides inline styles written to `<html>` and `<body>` by the Hub
    renderer using `!important` declarations scoped to the active theme class.

    # Inputs

    `args` (attribute set)
    : `selector` (required)
      : CSS selector targeting the Hub root and body for this mode

      `colors` (required)
      : Catppuccin flavor color map containing `.hex` values

      `accent` (required)
      : Catppuccin accent key

      `isDark` (required)
      : Whether this block targets dark mode or light mode

    # Type
    ```
    mkCssBlock :: AttrSet -> String
    ```

    # Examples
    :::{.example}
    ## Dark mode CSS block
    ```nix
    lib.strings.hasInfix "--background:" (mkCssBlock {
      selector = "html:has(> body.theme-dark), body.theme-dark";
      colors = palette.mocha.colors;
      accent = "flamingo";
      isDark = true;
    })
    => true
    ```
    :::
  */
  mkCssBlock =
    {
      selector,
      colors,
      accent,
      isDark,
    }:
    let
      accentHex = colors.${accent}.hex;
      primaryFg = if isDark then colors.crust.hex else colors.base.hex;
      scrim =
        if isDark then
          "color-mix(in srgb, ${colors.crust.hex} 65%, transparent)"
        else
          "color-mix(in srgb, ${colors.text.hex} 28%, transparent)";
      glassHighlight =
        if isDark then
          "color-mix(in srgb, ${colors.text.hex} 8%, transparent)"
        else
          "rgba(255, 255, 255, 0.8)";
    in
    ''
      ${selector} {
        --background: ${colors.base.hex} !important;
        --body-background: ${colors.base.hex} !important;
        --content: ${colors.base.hex} !important;
        --shell: ${colors.crust.hex} !important;
        --shell-canvas: ${colors.base.hex} !important;
        --sidebar: ${colors.mantle.hex} !important;
        --sidebar-secondary: ${colors.surface0.hex} !important;
        --sidebar-muted: color-mix(in srgb, ${colors.surface0.hex} 50%, ${colors.mantle.hex}) !important;
        --card: ${colors.mantle.hex} !important;
        --glass: ${colors.mantle.hex} !important;
        --muted: ${colors.surface0.hex} !important;
        --secondary: ${colors.surface0.hex} !important;
        --scrim: ${scrim} !important;
        --home-glow: color-mix(in srgb, ${accentHex} 12%, transparent) !important;

        --onyx-frame: ${colors.mantle.hex} !important;
        --onyx-well: ${colors.crust.hex} !important;
        --onyx-raised: ${colors.surface0.hex} !important;
        --onyx-selected: ${colors.surface1.hex} !important;
        --onyx-key: ${colors.surface1.hex} !important;

        --border: ${colors.surface0.hex} !important;
        --card-border: ${colors.surface1.hex} !important;
        --glass-border: ${colors.surface1.hex} !important;
        --glass-highlight: ${glassHighlight} !important;
        --nux-focus-ring: ${accentHex} !important;
        --focus-ring-color: ${accentHex} !important;
        --focus-ring-offset-color: ${colors.base.hex} !important;

        --foreground: ${colors.text.hex} !important;
        --secondary-foreground: ${colors.subtext1.hex} !important;
        --muted-foreground: ${colors.subtext0.hex} !important;
        --placeholder: ${colors.overlay1.hex} !important;
        --code-foreground: ${colors.pink.hex} !important;

        --primary: ${accentHex} !important;
        --primary-foreground: ${primaryFg} !important;
        --cta: ${accentHex} !important;
        --cta-foreground: ${primaryFg} !important;
        --link: ${colors.blue.hex} !important;
        --success: ${colors.green.hex} !important;
        --warning: ${colors.yellow.hex} !important;
        --error: ${colors.red.hex} !important;

        --chart-1: ${colors.blue.hex} !important;
        --chart-2: ${colors.yellow.hex} !important;
        --chart-3: ${colors.green.hex} !important;
        --chart-4: ${colors.mauve.hex} !important;
        --chart-5: ${colors.red.hex} !important;
        --chart-6: ${colors.sky.hex} !important;
        --chart-blue: ${colors.blue.hex} !important;
        --chart-green: ${colors.green.hex} !important;
        --chart-purple: ${colors.mauve.hex} !important;
        --chart-yellow: ${colors.yellow.hex} !important;
        --chart-orange: ${colors.peach.hex} !important;
        --chart-red: ${colors.red.hex} !important;

        --editor-line-number-foreground: ${colors.overlay0.hex} !important;
        --editor-code-block-background: ${colors.mantle.hex} !important;
        --editor-selection-background: color-mix(in srgb, ${accentHex} 35%, transparent) !important;
        --editor-comment-selection-background: color-mix(in srgb, ${accentHex} 22%, transparent) !important;
        --editor-diff-inserted-line-background: color-mix(in srgb, ${colors.green.hex} 15%, transparent) !important;
        --editor-diff-inserted-text-background: color-mix(in srgb, ${colors.green.hex} 28%, transparent) !important;
        --editor-diff-removed-line-background: color-mix(in srgb, ${colors.red.hex} 15%, transparent) !important;
        --editor-diff-removed-text-background: color-mix(in srgb, ${colors.red.hex} 28%, transparent) !important;
        --editor-find-match-background: color-mix(in srgb, ${colors.yellow.hex} 30%, transparent) !important;
        --editor-find-current-background: color-mix(in srgb, ${colors.peach.hex} 45%, transparent) !important;
        --editor-find-current-border: ${colors.peach.hex} !important;
        --scrollbar-shadow: ${colors.crust.hex} !important;

        --syntax-default-fg: ${colors.text.hex} !important;
        --syntax-comment: ${colors.overlay2.hex} !important;
        --syntax-punctuation: ${colors.overlay2.hex} !important;
        --syntax-property: ${colors.blue.hex} !important;
        --syntax-deleted: ${colors.red.hex} !important;
        --syntax-inserted: ${colors.green.hex} !important;
        --syntax-tag: ${colors.mauve.hex} !important;
        --syntax-constant: ${colors.peach.hex} !important;
        --syntax-number: ${colors.peach.hex} !important;
        --syntax-string: ${colors.green.hex} !important;
        --syntax-attr-name: ${colors.yellow.hex} !important;
        --syntax-builtin: ${colors.red.hex} !important;
        --syntax-operator: ${colors.sky.hex} !important;
        --syntax-variable: ${colors.text.hex} !important;
        --syntax-attr-value: ${colors.green.hex} !important;
        --syntax-keyword: ${colors.mauve.hex} !important;
        --syntax-function: ${colors.blue.hex} !important;
        --syntax-class-name: ${colors.yellow.hex} !important;
        --syntax-regex: ${colors.pink.hex} !important;
      }
    '';

  fontsCss = lib.strings.concatStringsSep "\n" (
    lib.lists.optionals (cfg.fonts.sans != null) [
      ''
        :root, html, body {
          --font-sans: ${cfg.fonts.sans} !important;
          --sw-font: ${cfg.fonts.sans} !important;
          font-family: ${cfg.fonts.sans} !important;
        }
      ''
    ]
    ++ lib.lists.optionals (cfg.fonts.mono != null) [
      ''
        :root, html, body {
          --font-mono: ${cfg.fonts.mono} !important;
          --sw-mono: ${cfg.fonts.mono} !important;
        }
        code, pre, kbd, samp, .font-mono, .cm-scroller, .monaco-editor .view-lines, .xterm {
          font-family: ${cfg.fonts.mono} !important;
        }
      ''
    ]
  );

  themeCss = pkgs.writeText "antigravity-hub-catppuccin.css" (
    lib.strings.concatStringsSep "\n" (
      [
        (mkCssBlock {
          selector = "html:has(> body.theme-dark), body.theme-dark";
          colors = darkColors;
          inherit (cfg) accent;
          isDark = true;
        })
        (mkCssBlock {
          selector = "html:has(> body.theme-light), body.theme-light";
          colors = lightColors;
          inherit (cfg) accent;
          isDark = false;
        })
      ]
      ++ lib.lists.optional (fontsCss != "") fontsCss
    )
  );

  injectorScript = writePython315 pkgs "antigravity-hub-theme.py" { } ./hub-theme.py;
  injector = pkgs.writeShellApplication {
    name = "antigravity-hub-theme";
    meta.mainProgram = "antigravity-hub-theme";
    text = ''
      exec ${injectorScript} \
        --port ${toString hubPort} \
        --css ${themeCss} \
        "$@"
    '';
  };

  agentLabel = "org.nix-community.home.antigravity-hub-theme";
  agentFile = "Library/LaunchAgents/${agentLabel}.plist";
  agentPlist = (pkgs.formats.plist { }).generate "${agentLabel}.plist" {
    Label = agentLabel;
    ProgramArguments = [
      "/bin/sh"
      "-c"
      "/bin/wait4path /nix/store && exec ${lib.meta.getExe injector}"
    ];
    RunAtLoad = true;
    KeepAlive = true;
    Umask = 63;
  };
in
{
  options.catppuccin.antigravity-hub = {
    enable = lib.options.mkEnableOption "Catppuccin for Antigravity Hub" // {
      default = config.catppuccin.autoEnable;
      defaultText = lib.options.literalExpression "config.catppuccin.autoEnable";
    };
    flavor = lib.options.mkOption {
      inherit (options.catppuccin.flavor) type;
      default = config.catppuccin.flavor;
      defaultText = lib.options.literalExpression "config.catppuccin.flavor";
      description = "Catppuccin flavor for Antigravity Hub";
    };
    accent = lib.options.mkOption {
      inherit (options.catppuccin.accent) type;
      default = config.catppuccin.accent;
      defaultText = lib.options.literalExpression "config.catppuccin.accent";
      description = "Catppuccin accent for Antigravity Hub";
    };
    themeMode = lib.options.mkOption {
      type = lib.types.nullOr (
        lib.types.enum [
          "THEME_MODE_DARK"
          "THEME_MODE_LIGHT"
          "THEME_MODE_INHERIT"
        ]
      );
      default = null;
      description = ''
        Optional `userSettings.themeMode` override merged into
        `~/.gemini/config/config.json`. Leave null to preserve the user's
        interactive Dark/Light/Auto selection while theming both modes.
      '';
    };
    cdpInjection.enable = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Inject exact Catppuccin surface, border, status, diff, and syntax CSS
        tokens over localhost CDP whenever
        `euvlok.home.antigravity-hub.remoteDebuggingPort` is configured.
      '';
    };
    fonts = {
      sans = lib.options.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional CSS font-family stack for Antigravity Hub UI text.";
      };
      mono = lib.options.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "Optional CSS font-family stack for Antigravity Hub code and terminal blocks.";
      };
    };
  };

  config = lib.attrsets.optionalAttrs hasHubModule (
    lib.modules.mkMerge [
      (lib.modules.mkIf active {
        programs.antigravity.config.userSettings = mkSettingsDefaults lib (
          {
            customThemeSeedsDark = mkSeeds darkColors cfg.accent "crust";
            customThemeSeedsLight = mkSeeds lightColors cfg.accent "base";
          }
          // lib.attrsets.optionalAttrs (cfg.themeMode != null) {
            inherit (cfg) themeMode;
          }
        );
      })
      (lib.modules.mkIf cdpActive {
        xdg.config.files."antigravity/catppuccin.css".source = themeCss;
      })
      (lib.attrsets.optionalAttrs (isLinux && lib.attrsets.hasAttrByPath [ "systemd" "services" ] options)
        (
          lib.modules.mkIf cdpActive {
            systemd.services.antigravity-hub-theme = {
              description = "Catppuccin CSS injector for Antigravity Hub";
              after = [ "graphical-session.target" ];
              partOf = [ "graphical-session.target" ];
              wantedBy = [ "graphical-session.target" ];
              serviceConfig = {
                ExecStart = lib.meta.getExe injector;
                UMask = "0077";
                Restart = "on-failure";
                RestartSec = 2;
              };
            };
          }
        )
      )
      (lib.modules.mkIf (cdpActive && isDarwin) {
        files.${agentFile} = {
          type = "copy";
          source = agentPlist;
          permissions = "0444";
        };
        euvlok.home.activation = ''
          (
            domain="gui/$(/usr/bin/id -u)"
            state=${lib.strings.escapeShellArg "${config.xdg.state.directory}/antigravity-hub-theme-agent"}
            if /bin/launchctl print "$domain/${agentLabel}" >/dev/null 2>&1; then
              [ "$(/usr/bin/readlink "$state")" != '${agentPlist}' ] || exit 0
              version=$(/usr/bin/sw_vers -productVersion)
              if [ "''${version%%.*}" -ge 26 ]; then
                /bin/launchctl bootout --wait "$domain/${agentLabel}"
              else
                /bin/launchctl bootout "$domain/${agentLabel}"
                /bin/sleep 1
              fi
            fi
            /bin/launchctl bootstrap "$domain" ${lib.strings.escapeShellArg "${config.directory}/${agentFile}"}
            ${pkgs.coreutils}/bin/mkdir -p "$(/usr/bin/dirname "$state")"
            ${pkgs.coreutils}/bin/ln -sfn '${agentPlist}' "$state"
          )
        '';
      })
    ]
  );
}
