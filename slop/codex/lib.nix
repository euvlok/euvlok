# Keep the CLI, profiles and desktop integrations on the same Codex settings
{
  config,
  lib,
  pkgs,
}:
let
  cfg = config.programs.codex;
  inherit (cfg) configDir settings;
in
{
  inherit configDir settings;
  servers =
    lib.optionalAttrs (
      cfg.enableMcpIntegration && config.programs.mcp.enable
    ) config.programs.mcp.servers
    // (settings.mcp_servers or { });

  environment = {
    CODEX_HOME = configDir;
  }
  // lib.attrsets.optionalAttrs (!pkgs.stdenvNoCC.hostPlatform.isDarwin) {
    CODEX_CLI_PATH = lib.meta.getExe config.euvlok.home.codex.package;
  };
}
