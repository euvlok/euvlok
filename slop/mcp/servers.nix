{
  config,
  hasSecret,
  lib,
  pkgs,
  secretNames,
  secrets,
}:
let
  packages = pkgs.unstable or pkgs;
  context7 =
    if hasSecret secretNames.context7 then
      pkgs.writeShellApplication {
        name = "context7-mcp";
        meta.mainProgram = "context7-mcp";
        text = ''
          CONTEXT7_API_KEY=$(< ${lib.strings.escapeShellArg secrets.${secretNames.context7}.path})
          export CONTEXT7_API_KEY
          exec ${lib.meta.getExe packages.context7-mcp} "$@"
        '';
      }
    else
      packages.context7-mcp;
  /**
    Wrap an MCP server to export the environment from a runtime SOPS template

    Return the original package if the host does not declare the secret

    # Inputs

    `options`
    : Required fields: `name` names the wrapper executable, `package` is a
      derivation with a `meta.mainProgram`, `secret` names the secret and
      its matching template, and `setup` is Bash to run after sourcing it

    # Type
    ```
    withEnvironment :: { name :: String; package :: Derivation; secret :: String; setup :: String; } -> Derivation
    ```

    # Examples
    :::{.example}
    ## `withEnvironment` usage example
    On a host without the GitLab secret:
    ```nix
    withEnvironment {
      name = "gitlab-mcp";
      package = packages.glab;
      secret = secretNames.gitlab;
      setup = "";
    }
    => packages.glab
    ```
    :::
  */
  withEnvironment =
    {
      name,
      package,
      secret,
      setup,
    }:
    if !hasSecret secret then
      package
    else
      pkgs.writeShellApplication {
        inherit name;
        meta.mainProgram = name;
        text = ''
          set -a
          # shellcheck source=/dev/null
          source ${lib.strings.escapeShellArg config.sops.templates.${secret}.path}
          set +a
          ${setup}
          exec ${lib.meta.getExe package} "$@"
        '';
      };
  forgejo = withEnvironment {
    name = "forgejo-mcp";
    package = packages.forgejo-mcp;
    secret = secretNames.forgejo;
    setup = ''
      : "''${FORGEJO_ACCESS_TOKEN:?Set FORGEJO_ACCESS_TOKEN}"
      case "''${FORGEJO_URL:-}" in
        https://* | http://*) ;;
        *)
          echo "Set FORGEJO_URL to a full http(s) URL" >&2
          exit 1
          ;;
      esac
    '';
  };
in
{
  clickup.url = "https://mcp.clickup.com/mcp";
  cloudflare.url = "https://mcp.cloudflare.com/mcp";
  context7.command = lib.meta.getExe context7;
  gitlab = {
    command = lib.meta.getExe (withEnvironment {
      name = "gitlab-mcp";
      package = packages.glab;
      secret = secretNames.gitlab;
      setup = ''
        : "''${GITLAB_HOST:?Set GITLAB_HOST}"
        : "''${GITLAB_TOKEN:?Set GITLAB_TOKEN}"
      '';
    });
    args = [
      "mcp"
      "serve"
    ];
    codex.env_vars = [
      "GITLAB_HOST"
      "GITLAB_TOKEN"
      "GLAB_CONFIG_DIR"
    ];
    codex.tool_timeout_sec = 120;
  };
  forgejo = {
    command = lib.meta.getExe forgejo;
    args = [
      "--transport"
      "stdio"
    ];
    env = lib.attrsets.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      # The native Go resolver can stall before the MCP handshake on macOS.
      GODEBUG = "netdns=go";
    };
    codex.env_vars = [
      "FORGEJO_URL"
      "FORGEJO_ACCESS_TOKEN"
    ];
    codex.tool_timeout_sec = 120;
  };
  nixos = {
    command = lib.meta.getExe packages.mcp-nixos;
    codex.tool_timeout_sec = 120;
  };
  openaiDeveloperDocs.url = "https://developers.openai.com/mcp";
}
