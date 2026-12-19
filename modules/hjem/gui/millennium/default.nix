{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.euvlok.home.millennium;
  jsonFormat = pkgs.formats.json { };

  pluginMeta =
    pkg:
    let
      meta = pkg.passthru.millenniumPlugin or null;
    in
    if meta == null then
      null
    else
      {
        inherit (meta) name;
        format = meta.format or "directory";
        writable = meta.writable or false;
        inherit pkg;
      };

  parsedPlugins = lib.lists.map pluginMeta cfg.plugins;
  validPlugins = lib.lists.filter (entry: entry != null) parsedPlugins;
  pluginNames = lib.lists.map (entry: entry.name) validPlugins;
  uniquePluginNames = lib.lists.unique pluginNames;

  immutablePlugins = lib.lists.filter (entry: !entry.writable) validPlugins;
  writablePlugins = lib.lists.filter (entry: entry.writable) validPlugins;

  effectiveSettings = lib.attrsets.recursiveUpdate (lib.attrsets.optionalAttrs
    (cfg.disablePluginUpdates && validPlugins != [ ])
    {
      general = {
        checkForPluginAndThemeUpdates = false;
        shouldShowThemePluginUpdateNotifications = false;
      };
    }
  ) cfg.settings;

  syncScript = pkgs.writers.writePython3 "millennium-sync" { } ./sync.py;
  syncSpec = jsonFormat.generate "millennium-sync-spec.json" {
    pluginsDir = "${config.xdg.data.directory}/millennium/plugins";
    configPath = "${config.xdg.config.directory}/millennium/config.json";
    statePath = "${config.xdg.state.directory}/millennium/managed-plugins.json";
    inherit (builtins) storeDir;
    writablePlugins = lib.lists.map (entry: {
      inherit (entry) name;
      source = "${entry.pkg}/share/millennium/plugins/${entry.name}";
    }) writablePlugins;
    enabledPlugins = pluginNames;
    settings = effectiveSettings;
  };
in
{
  options.euvlok.home.millennium = {
    enable = lib.options.mkEnableOption "Millennium plugin management";

    plugins = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      example = lib.options.literalExpression "[ pkgs.millennium-extendium pkgs.millennium-size-on-disk ]";
      description = ''
        Millennium plugin packages to install into
        `$XDG_DATA_HOME/millennium/plugins` and enable in `config.json`.
        Each package must provide `passthru.millenniumPlugin` and install its
        plugin under `$out/share/millennium/plugins/`.
      '';
    };

    disablePluginUpdates = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Disable Millennium's built-in plugin and theme update checks in
        `config.json` when plugins are declaratively managed.
      '';
    };

    settings = lib.options.mkOption {
      inherit (jsonFormat) type;
      default = { };
      description = ''
        Settings recursively merged into `$XDG_CONFIG_HOME/millennium/config.json`
        on Hjem activation while preserving Millennium's runtime state.
      '';
    };
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.lists.all (entry: entry != null) parsedPlugins;
        message = "Every package in euvlok.home.millennium.plugins must define passthru.millenniumPlugin.";
      }
      {
        assertion = lib.lists.all (
          entry:
          lib.lists.elem entry.format [
            "directory"
            "star"
          ]
        ) validPlugins;
        message = "Millennium plugin passthru.millenniumPlugin.format must be \"directory\" or \"star\".";
      }
      {
        assertion = lib.lists.all (entry: !(entry.format == "star" && entry.writable)) validPlugins;
        message = "Packed .star Millennium plugins cannot be marked writable.";
      }
      {
        assertion = lib.lists.length pluginNames == lib.lists.length uniquePluginNames;
        message = "euvlok.home.millennium.plugins contains duplicate plugin names.";
      }
    ];

    xdg.data.files = lib.attrsets.listToAttrs (
      lib.lists.map (
        entry:
        let
          relPath =
            if entry.format == "star" then
              "millennium/plugins/${entry.name}.star"
            else
              "millennium/plugins/${entry.name}";
        in
        lib.attrsets.nameValuePair relPath {
          source = "${entry.pkg}/share/${relPath}";
          clobber = true;
        }
      ) immutablePlugins
    );

    euvlok.home.activation = lib.strings.escapeShellArgs [
      syncScript
      syncSpec
    ];
  };
}
