{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.mcp;
  inherit (import ../lib.nix) mcpTransport;
  json = pkgs.formats.json { };
in
{
  options.programs.mcp = {
    enable = lib.mkEnableOption "shared Model Context Protocol configuration";
    servers = lib.mkOption {
      type = lib.types.attrsOf (lib.types.attrsOf json.type);
      default = { };
      description = "Shared MCP servers with a command (stdio) or URL (HTTP).";
    };
  };
  config = lib.mkIf cfg.enable {
    assertions = lib.mapAttrsToList (name: server: {
      assertion =
        (server ? command) != (server ? url)
        && (!(server ? url) || ((server.args or [ ]) == [ ] && (server.env or { }) == { }))
        && ((server.headers or { }) == { } || server ? url);
      message = "MCP server ${name} must specify either a local command with optional args/env or a URL with optional headers.";
    }) cfg.servers;
    xdg.config.files."mcp/mcp.json" = lib.mkIf (cfg.servers != { }) {
      source = json.generate "mcp.json" {
        mcpServers = lib.mapAttrs (
          _: server: mcpTransport (lib.filterAttrs (_: v: v != null && v != [ ] && v != { }) server)
        ) cfg.servers;
      };
    };
  };
}
