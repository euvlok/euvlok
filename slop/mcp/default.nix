{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  secrets = lib.attrsets.optionalAttrs (options ? sops) config.sops.secrets;
  secretNames = {
    context7 = "context7_api_key";
    forgejo = "forjego_tenjin";
    gitlab = "gitlab_simsoft";
  };
  /**
    Check whether the current host declares a SOPS secret

    # Inputs

    `name`
    : Key in `sops.secrets`, not the path to the secret on disk

    # Type
    ```
    hasSecret :: String -> Bool
    ```

    # Examples
    :::{.example}
    ## `hasSecret` usage example
    On a host without the SOPS module:
    ```nix
    hasSecret "context7_api_key"
    => false
    ```
    :::
  */
  hasSecret = name: secrets ? ${name};
  servers = import ./servers.nix {
    inherit
      config
      hasSecret
      lib
      pkgs
      secretNames
      secrets
      ;
  };
  /**
    Strip Codex-only settings before exporting a server to other clients

    # Inputs

    `server`
    : Server settings, optionally including a `codex` attribute

    # Type
    ```
    generic :: AttrSet -> AttrSet
    ```

    # Examples
    :::{.example}
    ## `generic` usage example
    ```nix
    generic { command = "mcp-nixos"; codex.tool_timeout_sec = 120; }
    => { command = "mcp-nixos"; }
    ```
    :::
  */
  generic = server: lib.attrsets.removeAttrs server [ "codex" ];
  ompServers = lib.attrsets.mapAttrs (_: server: lib.hm.mcp.addType (generic server)) servers;
  /**
    Add overridable Codex defaults to the shared MCP server settings

    # Inputs

    `server`
    : Shared server settings, optionally including a `codex` attribute set.
      Shared keys win over the corresponding Codex defaults

    # Type
    ```
    codexServer :: AttrSet -> AttrSet
    ```

    # Examples
    :::{.example}
    ## `codexServer` usage example
    ```nix
    (codexServer { command = "mcp-nixos"; codex.tool_timeout_sec = 120; }).tool_timeout_sec
    => lib.modules.mkDefault 120
    ```
    :::
  */
  codexServer =
    server:
    lib.attrsets.mapAttrs (_: lib.modules.mkDefault) (
      {
        enabled = true;
        startup_timeout_sec = 20;
        tool_timeout_sec = 60;
        default_tools_approval_mode = "auto";
      }
      // server.codex or { }
    )
    // generic server;
in
{
  config = lib.modules.mkMerge (
    [
      {
        programs.mcp = {
          enable = lib.modules.mkIf (
            config.programs.zed-editor.enable
            || config.programs.claude-code.enable
            || config.programs.antigravity-cli.enable
          ) true;
          servers = lib.attrsets.mapAttrs (_: generic) servers;
        };
        programs.claude-code.enableMcpIntegration = true;
        programs.antigravity-cli.enableMcpIntegration = true;
      }
      (lib.modules.mkIf config.programs.codex.enable {
        programs.codex.settings.mcp_servers = lib.attrsets.mapAttrs (_: codexServer) servers;
      })
    ]
    ++ lib.lists.optional (options ? sops.templates) {
      sops.templates =
        lib.attrsets.genAttrs
          (lib.lists.filter hasSecret [
            secretNames.gitlab
            secretNames.forgejo
          ])
          (secret: {
            content = config.sops.placeholder.${secret};
            mode = "0400";
          });
    }
    ++ lib.lists.optional (options ? euvlok.home.codex.omp.mcpServers) (
      lib.modules.mkIf config.programs.codex.enable {
        euvlok.home.codex.omp.mcpServers = ompServers;
      }
    )
    ++ lib.lists.optional (options ? programs.ai.omp.mcp) (
      lib.modules.mkIf config.programs.ai.omp.enable {
        programs.ai.omp.mcp.mcpServers = ompServers;
      }
    )
  );
}
