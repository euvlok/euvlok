{
  pkgs,
  lib,
  config,
  ...
}:
let
  catalog = import ./catalog.nix {
    inherit pkgs lib;
    inherit (config) xdg;
    inherit (config.environment) sessionVariables;
  };
  languageType = lib.types.submodule (
    { name, config, ... }:
    let
      definition = catalog.${name} or { };
      versionMap = definition.versionMap or { };
      displayName = lib.strings.toSentenceCase name;
      jsonType = (pkgs.formats.json { }).type;
      tomlType = (pkgs.formats.toml { }).type;
      # Default each leaf so overriding one setting preserves the rest
      defaultSettings = lib.attrsets.mapAttrsRecursive (_: lib.modules.mkDefault);
    in
    {
      options = {
        enable = lib.options.mkEnableOption "the ${displayName} development environment and tools";
        packages = lib.options.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
          description = "Standard ${displayName} toolchain packages";
        };
        extraPackages = lib.options.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
          description = "Extra packages to install alongside the ${displayName} toolchain";
        };
        sessionVariables = lib.options.mkOption {
          type = lib.types.attrsOf lib.types.str;
          default = { };
          description = "Environment variables for the ${displayName} toolchain";
        };
        binPaths = lib.options.mkOption {
          type = lib.types.listOf lib.types.path;
          default = [ ];
          description = "Directories for executables installed by ${displayName} tools";
        };
        mitos = {
          languageServers = lib.options.mkOption {
            type = tomlType;
            default = { };
            description = "MitOS language server definitions for ${displayName}";
          };
          languages = lib.options.mkOption {
            type = lib.types.listOf tomlType;
            default = [ ];
            description = "MitOS language definitions for ${displayName}";
          };
        };
        zed = {
          extensions = lib.options.mkOption {
            type = lib.types.listOf lib.types.str;
            default = [ ];
            description = "Zed extensions for ${displayName}";
          };
          languages = lib.options.mkOption {
            type = jsonType;
            default = { };
            description = "Zed language settings for ${displayName}";
          };
          lsp = lib.options.mkOption {
            type = jsonType;
            default = { };
            description = "Zed language server settings for ${displayName}; binary paths must be absolute";
          };
        };
        versions = lib.options.mkOption {
          type = lib.types.attrsOf lib.types.package;
          default = { };
          description = "Available ${displayName} SDK versions";
        };
        version = lib.options.mkOption {
          type = lib.types.nullOr (lib.types.enum (lib.attrsets.attrNames config.versions));
          default =
            if versionMap == { } then
              null
            else
              lib.lists.last (lib.lists.sort lib.strings.versionOlder (lib.attrsets.attrNames versionMap));
          description = "SDK version to install, or null for no additional SDK";
        };
      };

      config = {
        packages =
          (definition.packages or [ ])
          ++ lib.lists.optional (config.version != null) config.versions.${config.version};
        sessionVariables = defaultSettings (definition.sessionVariables or { });
        binPaths = definition.binPaths or [ ];
        versions = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) versionMap;
        mitos = {
          languageServers = defaultSettings (definition.mitos.languageServers or { });
          languages = definition.mitos.languages or [ ];
        };
        zed = {
          extensions = definition.zed.extensions or [ ];
          languages = defaultSettings (definition.zed.languages or { });
          lsp = defaultSettings (definition.zed.lsp or { });
        };
      };
    }
  );
  enabledLanguages = lib.lists.filter (language: language.enable) (
    lib.attrsets.attrValues config.euvlok.home.languages
  );
  enabledLanguagePackages = lib.lists.concatMap (
    language: language.packages ++ language.extraPackages
  ) enabledLanguages;
in
{
  imports = [
    (lib.modules.importApply ./environment.nix { inherit enabledLanguages; })
    (lib.modules.importApply ./mitos.nix { inherit enabledLanguages; })
    (lib.modules.importApply ./zed.nix { inherit enabledLanguages; })
  ];

  options.euvlok.home = {
    languages = lib.options.mkOption {
      type = lib.types.attrsOf languageType;
      default = { };
      description = "Language toolchains and their editor integrations";
    };
    languagePackages = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      internal = true;
      readOnly = true;
      description = "Packages for enabled language toolchains and shared development tools";
    };
  };

  config = {
    euvlok.home.languages = lib.attrsets.mapAttrs (_: _: { }) catalog;
    euvlok.home.languagePackages =
      (lib.attrsets.attrValues {
        inherit (pkgs.unstable)
          shellcheck
          shfmt
          bash-language-server
          taplo
          typos-lsp
          yaml-language-server
          ;
      })
      ++ enabledLanguagePackages;
    packages = config.euvlok.home.languagePackages;
  };
}
