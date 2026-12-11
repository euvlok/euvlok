{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.euvlok.home.nixcord.sunbird;
  package = pkgs.callPackage ../../../../packages/sunbird-plugins { };
  inherit (package) artifacts catalog;
  discord = config.programs.nixcord.discord;
  runtimeVersion = discord.phoenix.sunbird.package.SUNBIRD_VERSION;
  inherit (pkgs.stdenvNoCC) hostPlatform;
  os = if hostPlatform.isDarwin then "macos" else hostPlatform.parsed.kernel.name;
  arch = hostPlatform.parsed.cpu.name;
  # Match Sunbird's platform labels for supported Phoenix desktops
  targets = [
    "desktop"
    os
    "${os}-${arch}"
  ]
  ++ lib.lists.optional (arch == "x86_64") "${os}-x86"
  ++ lib.lists.optionals (arch == "aarch64") [
    "${os}-arm"
    "${os}-arm64"
  ];
  installed = lib.lists.filter (
    name: lib.lists.any (target: lib.lists.elem target targets) (catalog.${name}.platform or targets)
  ) cfg.plugins;
  undeclared = lib.lists.subtractLists cfg.plugins (lib.attrsets.attrNames cfg.settings);

  pluginDir = toString discord.phoenix.sunbird.pluginsDir;
  target = "${builtins.dirOf pluginDir}/plugins.json";
  stamp = "${config.xdg.state.directory}/euvlok/sunbird-${builtins.hashString "sha256" target}.json";
  settingType = lib.types.oneOf [
    lib.types.bool
    lib.types.number
    lib.types.str
    (lib.types.listOf lib.types.str)
  ];
  installedSettings = lib.attrsets.filterAttrs (name: _: lib.lists.elem name installed) cfg.settings;
  havePlugins = cfg.plugins != [ ];
  json = pkgs.formats.json { };
  declarative = json.generate "sunbird-settings.json" installedSettings;

  applySettings = pkgs.writeShellApplication {
    name = "sunbird-settings";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.diffutils
      pkgs.jq
    ];
    text = ''
      target=$1
      declared=$2
      stamp=$3
      # Retain the previous declaration across the home-management cutover
      legacy_stamp=${lib.escapeShellArg "${config.xdg.state.directory}/home-manager/sunbird-${builtins.hashString "sha256" target}.json"}
      if [[ ! -e $stamp && -f $legacy_stamp ]]; then
        mkdir -p -- "''${stamp%/*}"
        mv -- "$legacy_stamp" "$stamp"
      fi
      previous=$stamp
      if [[ ! -e $stamp && ! -L $stamp ]]; then
        previous=/dev/null
        if jq -e 'length == 0' "$declared" > /dev/null; then
          exit 0
        fi
      elif cmp -s -- "$declared" "$stamp"; then
        exit 0
      fi

      existing=$target
      missing=false
      if [[ ! -e $target && ! -L $target ]]; then
        existing=/dev/null
        missing=true
      fi

      mkdir -p -- "''${target%/*}" "''${stamp%/*}"
      target_tmp=$(mktemp "$target.XXXXXX")
      stamp_tmp=
      trap 'rm -f -- "$target_tmp" ''${stamp_tmp:+"$stamp_tmp"}' EXIT
      # Only apply changed declarations, preserving other in-app edits
      jq -es --argjson missing "$missing" \
        --slurpfile declared "$declared" --slurpfile previous "$previous" '
          (if $missing then {}
           elif length == 1 and (.[0] | type) == "object" then .[0]
           else error("expected a Sunbird settings object")
           end)
          | ($previous[0] // {}) as $old
          | $declared[0] as $new
          | reduce ($old + $new | keys_unsorted[]) as $plugin (.;
              reduce (($old[$plugin] // {}) + ($new[$plugin] // {}) | keys_unsorted[]) as $key (.;
                if $old[$plugin][$key] == $new[$plugin][$key] then .
                elif $new[$plugin][$key] == null then del(.settings[$plugin][$key])
                else .settings[$plugin][$key] = $new[$plugin][$key]
                end
              )
            )
        ' -- "$existing" > "$target_tmp"
      stamp_tmp=$(mktemp "$stamp.XXXXXX")
      cat -- "$declared" > "$stamp_tmp"
      if ! cmp -s -- "$target_tmp" "$existing"; then
        mv -fT -- "$target_tmp" "$target"
      fi
      mv -fT -- "$stamp_tmp" "$stamp"
    '';
  };
in
{
  options.euvlok.home.nixcord.sunbird = {
    plugins = lib.options.mkOption {
      type = lib.types.listOf (lib.types.enum (lib.attrsets.attrNames catalog));
      default = [ ];
      example = [
        "call-timer"
        "clear-urls"
      ];
      description = ''
        Sunbird plugins to install for Discord Phoenix, by catalog name.
        Plugins that do not support the host platform are skipped. Nix only
        installs the bundle; turn plugins on or off in Phoenix's Sunbird
        settings.
      '';
    };

    settings = lib.options.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf settingType);
      default = { };
      example."text-replace".rules = "example.com=>example.org";
      description = ''
        Settings for declared Sunbird plugins, keyed by plugin and setting.
        Changing a value in Nix applies the change on activation; removing the
        value restores its default. Other settings and plugin toggles stay in
        Sunbird.
      '';
    };
  };

  config = lib.modules.mkIf config.euvlok.home.nixcord.enable {
    assertions = [
      {
        assertion = !havePlugins || (discord.phoenix.enable && discord.phoenix.sunbird.enable);
        message = "euvlok.home.nixcord.sunbird requires programs.nixcord.discord.phoenix.sunbird.enable";
      }
      {
        # Sunbird compares build stamps lexicographically when gating plugin updates
        assertion = !havePlugins || runtimeVersion >= package.loaderVersion;
        message =
          "Sunbird plugins ${package.version} require loader ${package.loaderVersion} or newer "
          + "(found ${runtimeVersion}); update Sunbird or run `nix run .#update-sunbird-plugins`";
      }
      {
        assertion = undeclared == [ ];
        message = "Declare Sunbird plugins before setting their options: ${lib.strings.concatStringsSep ", " undeclared}";
      }
    ];

    # Nixcord installs plugins as .js; preserve the catalog's actual extension
    # and replace copies installed or updated from Phoenix's catalog
    files = lib.attrsets.genAttrs' installed (
      name:
      let
        artifact = artifacts.${name};
      in
      lib.attrsets.nameValuePair
        (lib.strings.removePrefix "${config.directory}/" "${pluginDir}/${artifact}")
        {
          source = "${package}/${artifact}";
          clobber = true;
        }
    );

    euvlok.home.activation = lib.mkIf (discord.phoenix.enable && discord.phoenix.sunbird.enable) ''
      ${lib.getExe applySettings} ${
        lib.escapeShellArgs [
          target
          declarative
          stamp
        ]
      }
    '';
  };
}
