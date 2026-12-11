{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.claude-code;
  json = pkgs.formats.json { };
  mergeSettings = import ./mutable-settings.nix { inherit lib pkgs; };
  inherit (import ./lib.nix) mcpTransport;
  shared = lib.optionalAttrs (
    cfg.enableMcpIntegration && config.programs.mcp.enable
  ) config.programs.mcp.servers;
  servers = shared // cfg.mcpServers;
  disabled = lib.attrNames (
    lib.filterAttrs (_: s: !(s.enabled or true) || (s.disabled or false)) servers
  );
  settings =
    cfg.settings
    // {
      "$schema" = "https://json.schemastore.org/claude-code-settings.json";
    }
    // lib.optionalAttrs (disabled != [ ]) {
      disabledMcpjsonServers = lib.unique ((cfg.settings.disabledMcpjsonServers or [ ]) ++ disabled);
    };
  # The manifest name is part of every MCP tool ID used in saved grants
  plugin = pkgs.linkFarm "claude-mcp-plugin" {
    ".claude-plugin/plugin.json" = json.generate "plugin.json" { name = "hm"; };
    ".mcp.json" = json.generate "mcp.json" {
      mcpServers = lib.mapAttrs (_: server: removeAttrs (mcpTransport server) [ "enabled" ]) servers;
    };
  };
  hasSettings = cfg.settings != { } || disabled != [ ];
in
{
  options.programs.claude-code = {
    enable = lib.mkEnableOption "Claude Code";
    package = lib.mkPackageOption pkgs "claude-code" { nullable = true; };
    configDir = lib.mkOption {
      type = lib.types.path;
      default = "${config.directory}/.claude";
    };
    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = false;
    };
    settings = lib.mkOption {
      inherit (json) type;
      default = { };
    };
    skills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
    };
    enableMcpIntegration = lib.mkEnableOption "shared MCP servers in Claude Code";
    mcpServers = lib.mkOption {
      type = lib.types.attrsOf json.type;
      default = { };
    };
  };

  config = lib.mkIf cfg.enable {
    packages = lib.optional (cfg.package != null) cfg.package;
    environment.sessionVariables.CLAUDE_CONFIG_DIR = lib.mkIf (
      cfg.configDir != "${config.directory}/.claude"
    ) cfg.configDir;
    euvlok.home.activation = lib.mkIf (hasSettings && cfg.mutableSettings) (mergeSettings {
      path = "${cfg.configDir}/settings.json";
      value = settings;
    });
    files =
      lib.mapAttrs' (
        name: source:
        lib.nameValuePair "claude/skills/${name}" {
          inherit source;
          relativeTo = cfg.configDir;
          target = "skills/${name}";
        }
      ) cfg.skills
      // {
        "claude/settings.json" = lib.mkIf (hasSettings && !cfg.mutableSettings) {
          relativeTo = cfg.configDir;
          target = "settings.json";
          source = json.generate "settings.json" settings;
        };
        "claude/mcp-plugin" = lib.mkIf (servers != { }) {
          relativeTo = cfg.configDir;
          # Preserve the existing personal plugin identity across generations
          target = "skills/claude-code-home-manager";
          source = plugin;
        };
      };
  };
}
