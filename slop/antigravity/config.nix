{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  inherit (import ../lib.nix) mcpTransport;
  json = pkgs.formats.json { };
  mergeSettings = import ../mutable-settings.nix { inherit lib pkgs; };
  shared = lib.optionalAttrs (cfg.enableMcpIntegration && config.programs.mcp.enable) (
    lib.mapAttrs (_: mcpTransport) config.programs.mcp.servers
  );
  servers = lib.recursiveUpdate (shared // (cfg.settings.mcpServers or { })) cfg.mcpServers;
  transform =
    server:
    let
      remote = server ? url || server ? httpUrl || server ? serverUrl;
    in
    lib.filterAttrs (_: value: value != null && value != { } && (cfg.mutableSettings || value != [ ])) (
      removeAttrs server (
        [
          "url"
          "httpUrl"
          "enabled"
        ]
        ++ lib.optionals remote [
          "command"
          "args"
          "env"
        ]
      )
      // lib.optionalAttrs (server ? url || server ? httpUrl) {
        serverUrl = server.url or server.httpUrl;
      }
      // lib.optionalAttrs (server ? enabled && (cfg.mutableSettings || !server.enabled)) {
        disabled = !server.enabled;
      }
    );
  settings = lib.recursiveUpdate (lib.optionalAttrs (cfg.permissions != null) {
    inherit (cfg) permissions;
  }) (removeAttrs cfg.settings [ "mcpServers" ]);
  managed =
    lib.optionalAttrs (settings != { }) {
      ".gemini/antigravity-cli/settings.json" = {
        value = settings;
      };
    }
    // lib.optionalAttrs (servers != { }) {
      ".gemini/config/mcp_config.json" = {
        format = "json5";
        value.mcpServers = lib.mapAttrs (_: transform) servers;
      };
    };
  skillsDir = ".gemini/antigravity-cli/skills";
in
{
  options.programs.antigravity-cli = {
    enable = lib.mkEnableOption "Antigravity CLI";
    package = lib.mkPackageOption pkgs "antigravity-cli" { nullable = true; };
    enableMcpIntegration = lib.mkEnableOption "shared MCP servers in Antigravity";
    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    settings = lib.mkOption {
      inherit (json) type;
      default = { };
    };
    mcpServers = lib.mkOption {
      type = lib.types.attrsOf json.type;
      default = { };
    };
    permissions = lib.mkOption {
      type = lib.types.nullOr (lib.types.attrsOf (lib.types.listOf lib.types.str));
      default = null;
    };
    skills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
    };
    commands = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            description = lib.mkOption { type = lib.types.str; };
            prompt = lib.mkOption { type = lib.types.lines; };
          };
        }
      );
      default = { };
    };
  };

  config = lib.mkIf cfg.enable {
    packages = lib.optional (cfg.package != null) cfg.package;
    euvlok.home.activation = lib.mkIf cfg.mutableSettings (
      lib.concatLines (
        lib.mapAttrsToList (
          name: args: mergeSettings (args // { path = "${config.directory}/${name}"; })
        ) managed
      )
    );
    files =
      lib.optionalAttrs (!cfg.mutableSettings) (
        lib.mapAttrs (name: file: {
          source = json.generate (baseNameOf name) file.value;
        }) managed
      )
      // lib.mapAttrs' (
        name: source: lib.nameValuePair "${skillsDir}/${name}" { inherit source; }
      ) cfg.skills
      // lib.mapAttrs' (
        name: command:
        let
          skill = lib.replaceStrings [ "/" ] [ ":" ] name;
        in
        lib.nameValuePair "${skillsDir}/${skill}/SKILL.md" {
          text = ''
            ---
            name: ${skill}
            description: ${command.description}
            ---

            ${command.prompt}
          '';
        }
      ) cfg.commands;
  };
}
