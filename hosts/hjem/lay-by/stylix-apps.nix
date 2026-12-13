{
  osConfig,
  lib,
  options,
  pkgs,
  stylixInput,
  ...
}:
let
  inherit (osConfig.lib.stylix) colors;
  hex = colors.withHashtag;
  inherit (osConfig.stylix) fonts opacity;
  target = path: stylixInput + ("/modules/" + path);
  zenArgs = {
    inherit colors;
    opacityHex = lib.toHexString (builtins.ceil (opacity.applications * 255));
  };
  spiceTheme = (import (target "spicetify/spicetify.nix")) {
    inherit lib options pkgs;
    mkTarget = { config }: config { inherit colors; };
  };
  zedTheme = colors {
    templateRepo = stylixInput.inputs.tinted-zed;
    target = "base16";
  };
  discordTheme = lib.strings.concatStringsSep "\n" [
    (import (target "discord/common/theme-header.nix"))
    (import (target "discord/common/font-theme.nix") fonts)
    (import (target "discord/common/color-theme.nix") colors)
  ];
  phoenixTheme = pkgs.writeText "stylix.theme.css" ''
    /**
     * @name Stylix
     * @author Stylix
     * @version 0.0.0
     * @description Theme configured via Stylix.
     * @mode ${if osConfig.stylix.polarity == "light" then "light" else "dark"}
     **/

    :root {
      --bg-tertiary: ${hex.base00};
      --bg-secondary: ${hex.base00};
      --bg-primary: ${hex.base01};
      --bg-elevated: ${hex.base02};
      --accent-color: ${hex.base0D};
      --text-normal: ${hex.base05};
      --text-muted: ${hex.base04};
      --ui-border-color: ${hex.base02};

      --status-positive: ${hex.base0B};
      --status-warning: ${hex.base0A};
      --status-danger: ${hex.base08};
      --text-feedback-positive: ${hex.base0B};
      --text-feedback-warning: ${hex.base09};
      --text-feedback-critical: ${hex.base08};
      --text-feedback-negative: ${hex.base08};
      --button-danger-background: ${hex.base08};
      --button-positive-background: ${hex.base0B};
    }
  '';
  fishTheme = colors { templateRepo = stylixInput.inputs.base16-fish; };
in
{
  programs.nixcord = {
    config.enabledThemes = [ "stylix.theme.css" ];
    discord.phoenix.sunbird.config = {
      plugins.desktop-themes = {
        enable = true;
        theme = "file:stylix.theme.css";
      };
      themes.stylix = phoenixTheme;
    };
  };
  programs.spicetify = spiceTheme.programs.spicetify;
  programs.zen-browser.profiles.default = {
    settings = {
      "font.name.monospace.x-western" = fonts.monospace.name;
      "font.name.sans-serif.x-western" = fonts.sansSerif.name;
      "font.name.serif.x-western" = fonts.serif.name;
      "zen.view.window.scheme" = 0;
      "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
      "reader.color_scheme" = "custom";
      "reader.custom_colors.background" = hex.base00;
      "reader.custom_colors.foreground" = hex.base05;
      "reader.custom_colors.selection-highlight" = hex.base04;
      "reader.custom_colors.unvisited-links" = hex.base0D;
      "reader.custom_colors.visited-links" = hex.base0E;
    };
    userChrome = import (target "zen-browser/userChrome.nix") zenArgs;
    userContent = import (target "zen-browser/userContent.nix") zenArgs;
  };
  programs.zed-editor.userSettings = {
    buffer_font_family = fonts.monospace.name;
    buffer_font_size = fonts.sizes.terminal * 4.0 / 3.0;
    ui_font_family = fonts.sansSerif.name;
    ui_font_size = fonts.sizes.applications * 4.0 / 3.0;
    theme = "Base16 ${colors.scheme-name}";
  };
  xdg.config.files."Vencord/themes/stylix.theme.css" = {
    text = discordTheme;
    clobber = true;
  };
  xdg.config.files."zed/themes/stylix.json".source = zedTheme;
  xdg.config.files."fish/conf.d/stylix.fish".text = ''
    if status is-interactive
      source ${fishTheme}
      if test -z "$TMUX"; and test -z "$ZELLIJ"
        base16-${colors.slug}
      end
    end
  '';
  environment.sessionVariables.FZF_DEFAULT_OPTS = "--color=bg:${hex.base00},bg+:${hex.base01},fg:${hex.base04},fg+:${hex.base06},header:${hex.base0D},hl:${hex.base0D},hl+:${hex.base0D},info:${hex.base0A},marker:${hex.base0C},pointer:${hex.base0C},prompt:${hex.base0A},spinner:${hex.base0C}";
  xdg.config.files."gitui/theme.ron".text = ''
    (
        selected_tab: Some("Reset"),
        command_fg: Some("${hex.base05}"),
        selection_bg: Some("${hex.base04}"),
        selection_fg: Some("${hex.base05}"),
        cmdbar_bg: Some("${hex.base01}"),
        cmdbar_extra_lines_bg: Some("${hex.base01}"),
        disabled_fg: Some("${hex.base04}"),
        diff_line_add: Some("${hex.base0B}"),
        diff_line_delete: Some("${hex.base08}"),
        diff_file_added: Some("${hex.base0A}"),
        diff_file_removed: Some("${hex.base08}"),
        diff_file_moved: Some("${hex.base0E}"),
        diff_file_modified: Some("${hex.base09}"),
        commit_hash: Some("${hex.base07}"),
        commit_time: Some("${hex.base05}"),
        commit_author: Some("${hex.base0D}"),
        danger_fg: Some("${hex.base08}"),
        push_gauge_bg: Some("${hex.base0D}"),
        push_gauge_fg: Some("${hex.base00}"),
        tag_fg: Some("${hex.base06}"),
        branch_fg: Some("${hex.base0C}")
    )
  '';
  rum.programs.mpv = {
    config = {
      osd-font = fonts.sansSerif.name;
      sub-font = fonts.sansSerif.name;
      background-color = ''"#000000"'';
      osd-back-color = builtins.toJSON hex.base01;
      osd-border-color = builtins.toJSON hex.base01;
      osd-color = builtins.toJSON hex.base05;
      osd-shadow-color = builtins.toJSON hex.base00;
    };

    scriptOpts = {
      uosc.color = lib.concatMapAttrsStringSep "," (name: value: "${name}=${value}") {
        background = colors.base00;
        background_text = colors.base05;
        foreground = colors.base05;
        foreground_text = colors.base00;
        success = colors.base0B;
        error = colors.base08;
      };

      modernz = {
        seekbarfg_color = hex.base0D;
        seekbarbg_color = hex.base03;
        seekbar_cache_color = hex.base03;
        window_title_color = hex.base03;
        window_controls_color = hex.base03;

        title_color = hex.base05;
        time_color = hex.base05;
        chapter_title_color = hex.base05;
        cache_info_color = hex.base05;

        middle_buttons_color = hex.base0D;
        side_buttons_color = hex.base03;
        playpause_color = hex.base0D;
        hover_effect_color = hex.base0E;
      };
    };
  };
  packages = [ pkgs.mangohud ];
  xdg.config.files."MangoHud/MangoHud.conf".text = ''
    fps_limit=200
    no_display
    font_size=${toString fonts.sizes.applications}
    font_size_text=${toString fonts.sizes.applications}
    font_scale=1.33333
    background_alpha=${toString opacity.popups}
    alpha=${toString opacity.applications}
    text_color=${colors.base05}
    text_outline_color=${colors.base00}
    background_color=${colors.base00}
    gpu_color=${colors.base0B}
    cpu_color=${colors.base0D}
    vram_color=${colors.base0C}
    media_player_color=${colors.base05}
    engine_color=${colors.base0E}
    wine_color=${colors.base0E}
    frametime_color=${colors.base0B}
    battery_color=${colors.base04}
    io_color=${colors.base0A}
    gpu_load_color=${colors.base0B}, ${colors.base0A}, ${colors.base08}
    cpu_load_color=${colors.base0B}, ${colors.base0A}, ${colors.base08}
    fps_color=${colors.base0B}, ${colors.base0A}, ${colors.base08}
  '';
}
