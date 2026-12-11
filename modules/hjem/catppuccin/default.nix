{ euvlokInputs }:
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  inherit (config.catppuccin)
    enable
    autoEnable
    flavor
    accent
    sources
    ;
  rumActive = name: config.rum.programs.${name}.enable or false;
  rumPort =
    name: settings:
    lib.attrsets.optionalAttrs (options.rum.programs.${name} or null != null) (
      lib.modules.mkIf (rumActive name) { rum.programs.${name} = settings; }
    );
  active = program: config.programs.${program}.enable or false;
  # The theme module is also available without the full application catalog
  port =
    name: settings:
    lib.optionalAttrs (options.programs.${name} or null != null) (
      lib.mkIf (active name) { programs.${name} = settings; }
    );
  theme = "catppuccin-${flavor}";
  title = lib.toSentenceCase flavor;
  zedFlavor = if flavor == "frappe" then "Frappé" else title;
  zedTheme = "Catppuccin ${zedFlavor}" + lib.optionalString (accent != "mauve") " (${accent})";
in
{
  imports = [
    (lib.modules.importApply ./options.nix { inherit euvlokInputs; })
    ../../../slop/antigravity/theme.nix
    ../../../slop/codex/theme.nix
    ../../../slop/opencode/theme.nix
    ./firefox/firefox.nix
    ./zen.nix
  ];

  config = lib.mkIf (enable && autoEnable) (
    lib.mkMerge [
      {
        environment.sessionVariables = {
          GLAMOUR_STYLE = "${sources.glamour}/catppuccin-${flavor}.json";
          FZF_DEFAULT_OPTS_FILE = lib.mkIf (rumActive "fzf") "${sources.fzf}/catppuccin-fzf-${flavor}.rc";
        };
        xdg.config.files = {
          "com.github.johnfactotum.Foliate/themes/${theme}.json".source = "${sources.foliate}/${theme}.json";
          "fish/themes/${theme}.theme" = lib.mkIf (rumActive "fish") {
            source = "${sources.fish}/static/${theme}.theme";
          };
          "fish/conf.d/catppuccin.fish" = lib.mkIf (rumActive "fish") {
            text = "fish_config theme choose ${theme}";
          };
          "ghostty/themes/${theme}" = lib.mkIf (rumActive "ghostty") {
            source = "${sources.ghostty}/${theme}.conf";
          };
          "gitui/theme.ron" = lib.mkIf (active "gitui") { source = "${sources.gitui}/${theme}.ron"; };
          "btop/themes/catppuccin_${flavor}.theme" = lib.mkIf (active "btop") {
            source = "${sources.btop}/catppuccin_${flavor}.theme";
          };
          "yazi/theme.toml" = lib.mkIf (rumActive "yazi") {
            source = "${sources.yazi}/${flavor}/${theme}-${accent}.toml";
          };
          "yazi/Catppuccin-${flavor}.tmTheme" = lib.mkIf (rumActive "yazi") {
            source = "${sources.bat}/Catppuccin ${title}.tmTheme";
          };
          "zed/themes/catppuccin.json" = lib.mkIf (active "zed-editor") {
            source = "${sources.zed}/catppuccin-${accent}.json";
          };
        };
      }
      (rumPort "ghostty" { settings.theme = "light:${theme},dark:${theme}"; })
      (port "btop" { settings.color_theme = "catppuccin_${flavor}.theme"; })
      (rumPort "kitty" {
        settings.include = "${pkgs.kitty-themes}/share/kitty-themes/themes/Catppuccin-${title}.conf";
      })
      (rumPort "nushell" {
        extraConfig = lib.mkBefore "source ${sources.nushell}/catppuccin_${flavor}.nu";
      })
      (rumPort "zsh" {
        initConfig = lib.mkOrder 950 "source '${sources.zsh-syntax-highlighting}/catppuccin_${flavor}-zsh-syntax-highlighting.zsh'";
      })
      (port "zellij" { settings.theme = theme; })
      (lib.optionalAttrs (lib.hasAttrByPath [ "rum" "misc" "gtk" ] options) (
        let
          iconTheme = if flavor == "latte" then "Papirus-Light" else "Papirus-Dark";
        in
        {
          rum.misc.gtk = {
            settings.icon-theme-name = lib.mkDefault iconTheme;
            packages = lib.optional (config.rum.misc.gtk.settings.icon-theme-name == iconTheme) (
              pkgs.catppuccin-papirus-folders.override { inherit accent flavor; }
            );
          };
        }
      ))
      (rumPort "mpv" { config.include = "${sources.mpv}/${flavor}/${accent}.conf"; })
      (rumPort "starship" {
        settings = lib.importTOML "${sources.starship}/${flavor}.toml" // {
          palette = "catppuccin_${flavor}";
          format = lib.mkDefault "$all";
        };
      })
      (port "zed-editor" {
        extensions = [ "catppuccin-icons" ];
        userSettings = {
          icon_theme = "Catppuccin ${zedFlavor}";
          theme = {
            light = zedTheme;
            dark = zedTheme;
          };
        };
      })
    ]
  );
}
