{
  config,
  euvlokData,
  lib,
  pkgs,
  ...
}:
let
  zed = config.programs.zed-editor;
  subscribedModel = {
    inherit (config.programs.codex.settings) model;
    enable_thinking = true;
    effort = config.programs.codex.settings.model_reasoning_effort;
    provider = "openai-subscribed";
  };
in
{
  # Zed's mutable settings merge retains keys removed from older generations
  home.activation.removeRetiredZedIntegrations =
    lib.modules.mkIf (zed.enable && zed.mutableUserSettings)
      (
        lib.hm.dag.entryAfter [ "zedSettingsActivation" ] (
          lib.hm.generators.mkImpureConfigMerger {
            inherit pkgs;
            path = "${config.xdg.configHome}/zed/settings.json";
            format = "json";
            empty = "{}";
            staticSettings = (pkgs.formats.json { }).generate "retired-zed-extensions.json" {
              mcp-server-context7 = false;
              mcp-server-github = false;
            };
            jqOperation = ''
              $dynamic
              | if .agent_servers == null then .
                else del(.agent_servers."codex-acp", .agent_servers.codex_openrouter) end
              | delpaths($static | keys | map(["context_servers", .]))
              | .auto_install_extensions += $static
            '';
          }
        )
      );

  programs.zed-editor = {
    enableMcpIntegration = true;
    installRemoteServer = true;
    package = pkgs.zed-editor;

    extensions = [
      "docker-compose"
      "dockerfile"
      "emmet"
      "git-firefly"
      "github-actions"
      "graphql"
    ];

    userKeymaps = [
      {
        context = "Workspace";
        bindings."ctrl-b" = "workspace::ToggleRightDock";
      }
    ];

    userSettings = lib.trivial.importJSON (euvlokData + "/zed/ashuramaruzxc/settings.json") // {
      agent = {
        dock = "right";
        model_parameters = [ ];
        sandbox_permissions.allow_unsandboxed = true;
        threads_sidebar.position = "right";
      }
      // lib.attrsets.optionalAttrs config.euvlok.home.codex.enable {
        default_model = subscribedModel;
        favorite_models = [ subscribedModel ];
      };

      agent_servers.Antigravity = {
        type = "custom";
        command = lib.meta.getExe (
          if config.programs.antigravity-cli.enable && config.programs.antigravity-cli.package != null then
            config.programs.antigravity-cli.package
          else
            pkgs.antigravity-cli
        );
        args = [
          "acp"
          "--disable-telemetry"
        ];
      };
    };
  };
}
