{
  config,
  lib,
  pkgs,
  ...
}:
let
  codexLib = import ./lib.nix;
  mkSettingsDefaults = import ../lib/defaults.nix;
  cfg = config.euvlok.home.codex;
  inherit (codexLib { inherit config lib pkgs; }) settings;
  servers =
    lib.attrsets.optionalAttrs (
      config.programs.codex.enableMcpIntegration && config.programs.mcp.enable
    ) config.programs.mcp.servers
    // (settings.mcp_servers or { });
  policies = {
    safe = {
      server = {
        default_tools_approval_mode = "prompt";
      };
      settings = {
        approval_policy = "on-request";
        approvals_reviewer = "user";
        default_permissions = ":workspace";
        apps._default.default_tools_approval_mode = "writes";
      };
    };
    review = {
      server = {
        enabled = false;
      };
      settings = {
        approval_policy = "never";
        default_permissions = ":read-only";
        apps._default.enabled = false;
        features.apps = false;
      };
    };
  };
in
{
  config = lib.modules.mkIf cfg.enable {
    programs.codex.profiles = lib.attrsets.mapAttrs (
      _: policy:
      mkSettingsDefaults lib (
        policy.settings
        // {
          web_search = "cached";
          mcp_servers = lib.attrsets.mapAttrs (_: _: policy.server) servers;
          plugins."unified-computer-use@openai-bundled".mcp_servers.cua_repl = policy.server;
        }
      )
    ) policies;
  };
}
