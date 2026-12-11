{
  config,
  euvlokData,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.programs.codex.settings) model model_reasoning_effort;
  subscribedModel = {
    inherit model;
    enable_thinking = true;
    effort = model_reasoning_effort;
    provider = "openai-subscribed";
  };
in
{
  programs.zed-editor = {
    # Retire keys that would otherwise survive the mutable merge
    settingsFilter = ''
      del(.agent_servers."codex-acp", .agent_servers.codex_openrouter,
          .context_servers."mcp-server-context7", .context_servers."mcp-server-github")
    '';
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
      "nu"
      "sql"
    ];

    userKeymaps = [
      {
        context = "Workspace";
        bindings."ctrl-b" = "workspace::ToggleRightDock";
      }
    ];

    userSettings = lib.trivial.importJSON (euvlokData + "/zed/ashuramaruzxc/settings.json") // {
      auto_install_extensions = {
        mcp-server-context7 = false;
        mcp-server-github = false;
      };
      agent = {
        default_profile = "write";
        dock = "right";
        model_parameters = [ ];
        sandbox_permissions.allow_unsandboxed = true;
        show_turn_stats = true;
        threads_sidebar.position = "right";
        use_modifier_to_send = true;
      }
      // lib.attrsets.optionalAttrs config.euvlok.home.codex.enable {
        commit_message_model = subscribedModel;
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
        default_config_options = {
          model = "gemini-4-neon";
          mode = "auto";
          thought_level = "high";
        };
        default_mode = "auto";
        favorite_config_option_values.model = [ "gemini-pro-orchestrator-neon" ];
      };

      disable_ai = false;
      edit_predictions.provider = "zed";
      lsp = {
        eslint.binary = {
          path = lib.meta.getExe' pkgs.unstable.vscode-langservers-extracted "vscode-eslint-language-server";
          arguments = [ "--stdio" ];
        };
        lua-language-server.settings.Lua.telemetry.enable = false;
      };
    };
  };
}
