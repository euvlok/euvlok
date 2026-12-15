{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity;
  inherit (import ../lib.nix) mcpTransport;
  json = pkgs.formats.json { };
  mergeSettings = import ../mutable-settings.nix { inherit lib pkgs; };
  sharedMcp = lib.attrsets.optionalAttrs (cfg.enableMcpIntegration && config.programs.mcp.enable) (
    lib.attrsets.mapAttrs (_: mcpTransport) config.programs.mcp.servers
  );
  servers = lib.attrsets.recursiveUpdate sharedMcp cfg.mcpServers;

  /**
    Convert a shared MCP server definition into Antigravity's `mcp_config.json`
    entry schema.

    Translates `url`/`httpUrl` to `serverUrl`, strips stdio-only keys on remote
    servers, converts `enabled` to `disabled`, and omits empty values.

    # Inputs

    `server`
    : MCP server attrset with either a local `command` or a remote URL

    # Type
    ```
    transformMcpServer :: AttrSet -> AttrSet
    ```

    # Examples
    :::{.example}
    ## Remote server conversion
    ```nix
    transformMcpServer { url = "https://example.com/mcp"; enabled = false; }
    => { disabled = true; serverUrl = "https://example.com/mcp"; }
    ```
    :::
  */
  transformMcpServer =
    server:
    let
      remote = server ? url || server ? httpUrl || server ? serverUrl;
    in
    lib.attrsets.filterAttrs
      (_: value: value != null && value != { } && (cfg.mutableSettings || value != [ ]))
      (
        lib.attrsets.removeAttrs server (
          [
            "url"
            "httpUrl"
            "enabled"
          ]
          ++ lib.lists.optionals remote [
            "command"
            "args"
            "env"
          ]
        )
        // lib.attrsets.optionalAttrs (server ? url || server ? httpUrl) {
          serverUrl = server.url or server.httpUrl;
        }
        // lib.attrsets.optionalAttrs (server ? enabled && (cfg.mutableSettings || !server.enabled)) {
          disabled = !server.enabled;
        }
      );

  managedFiles =
    lib.attrsets.optionalAttrs (servers != { }) {
      ".gemini/config/mcp_config.json" = {
        format = "json5";
        value.mcpServers = lib.attrsets.mapAttrs (_: transformMcpServer) servers;
      };
    }
    // lib.attrsets.optionalAttrs (cfg.hooks != { }) {
      ".gemini/config/hooks.json" = {
        value = cfg.hooks;
      };
    };

  skillsDir = ".gemini/config/skills";
  pluginsDir = ".gemini/config/plugins";
in
{
  options.programs.antigravity = {
    enable = lib.options.mkEnableOption "shared Antigravity configuration";
    enableMcpIntegration = lib.options.mkEnableOption "shared MCP servers in Antigravity";
    mutableSettings = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Merge declarative MCP and hook entries into writable JSON files under
        `~/.gemini/config/` on activation instead of replacing them with
        read-only Nix store symlinks.
      '';
    };
    mcpServers = lib.options.mkOption {
      type = lib.types.attrsOf json.type;
      default = { };
      description = ''
        MCP server definitions merged into `~/.gemini/config/mcp_config.json`
        for both Antigravity Hub and Antigravity CLI.
      '';
    };
    hooks = lib.options.mkOption {
      type = lib.types.attrsOf json.type;
      default = { };
      description = ''
        Named lifecycle hook entries merged into `~/.gemini/config/hooks.json`.
      '';
    };
    config = lib.options.mkOption {
      inherit (json) type;
      default = { };
      description = ''
        Declarative keys deep-merged into `~/.gemini/config/config.json` on
        activation. Always kept writable because the Antigravity Language Server
        writes runtime preferences, permissions, and plugin toggles to it.
      '';
    };
    skills = lib.options.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      description = ''
        Per-entry symlinks placed under `~/.gemini/config/skills/`, keeping the
        parent directory writable for UI-managed skills.
      '';
    };
    plugins = lib.options.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
      description = ''
        Per-entry symlinks placed under `~/.gemini/config/plugins/`, keeping the
        parent directory writable for Marketplace plugins.
      '';
    };
  };

  config = lib.modules.mkIf cfg.enable {
    euvlok.home.activation = lib.strings.concatLines (
      lib.lists.optionals cfg.mutableSettings (
        lib.attrsets.mapAttrsToList (
          name: args: mergeSettings (args // { path = "${config.directory}/${name}"; })
        ) managedFiles
      )
      ++ lib.lists.optional (cfg.config != { }) (mergeSettings {
        path = "${config.directory}/.gemini/config/config.json";
        value = cfg.config;
      })
    );

    files =
      lib.attrsets.optionalAttrs (!cfg.mutableSettings) (
        lib.attrsets.mapAttrs (name: file: {
          source = json.generate (baseNameOf name) file.value;
        }) managedFiles
      )
      // lib.attrsets.mapAttrs' (
        name: source: lib.attrsets.nameValuePair "${skillsDir}/${name}" { inherit source; }
      ) cfg.skills
      // lib.attrsets.mapAttrs' (
        name: source: lib.attrsets.nameValuePair "${pluginsDir}/${name}" { inherit source; }
      ) cfg.plugins;
  };
}
