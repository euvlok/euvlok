{ enabledLanguages }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.euvlok.home) languages languageSessionVariables;
  inherit (pkgs.unstable.luarocks) lua;
  rocksHome = "${config.xdg.data.directory}/luarocks";
in
{
  options.euvlok.home = {
    languageSessionVariables = lib.options.mkOption {
      type = lib.types.attrsOf lib.types.str;
      internal = true;
      default = { };
      description = "Session defaults from enabled language toolchains";
    };
    languageBinPaths = lib.options.mkOption {
      type = lib.types.listOf lib.types.path;
      internal = true;
      readOnly = true;
      description = "Executable search paths from enabled language toolchains";
    };
  };

  config = {
    euvlok.home.languageSessionVariables = lib.modules.mkMerge (
      map (language: language.sessionVariables) enabledLanguages
    );
    euvlok.home.languageBinPaths = lib.lists.concatMap (language: language.binPaths) enabledLanguages;
    environment.sessionVariables = lib.attrsets.mapAttrs (
      _: lib.modules.mkDefault
    ) languageSessionVariables;

    xdg.config.files = {
      "npm/npmrc" = lib.modules.mkIf languages.javascript.enable {
        text = ''
          cache=${config.xdg.cache.directory}/npm
          init-module=${config.xdg.config.directory}/npm/config/npm-init.js
          logs-dir=${config.xdg.state.directory}/npm/logs
          prefix=${config.xdg.data.directory}/npm
        '';
      };
      "luarocks/config-${lua.luaversion}.lua" = lib.modules.mkIf languages.lua.enable {
        text = lib.generators.toLua { asBindings = true; } {
          home_tree = rocksHome;
          rocks_trees = [
            {
              name = "user";
              root = rocksHome;
            }
            {
              name = "system";
              root = lua.pkgs.luarocks_bootstrap;
            }
          ];
        };
      };
    };

    xdg.state.files = {
      "node/.keep" = lib.modules.mkIf languages.javascript.enable { text = ""; };
      "python/.keep" = lib.modules.mkIf languages.python.enable { text = ""; };
    };
  };
}
