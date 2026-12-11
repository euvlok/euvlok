{
  # Keep the launcher's home, writable settings, and plugin paths in sync
  codexLib =
    {
      config,
      lib,
      pkgs,
    }:
    let
      inherit (config.programs.codex) configDir;
    in
    {
      inherit configDir;

      environment = {
        CODEX_HOME = configDir;
      }
      // lib.attrsets.optionalAttrs (!pkgs.stdenvNoCC.hostPlatform.isDarwin) {
        CODEX_CLI_PATH = lib.meta.getExe config.euvlok.home.codex.package;
      };

      settings = lib.trivial.defaultTo { } config.programs.codex.settings;

    };

  codexSettings = {
    model = "gpt-6.2-astra"; # 6.2-sol is unbearable to use on top of it being excessively slow
    model_reasoning_effort = "medium"; # change to medium to not rape usage that much
    plan_mode_reasoning_effort = "xhigh";
    approval_policy = "on-request";
    approvals_reviewer = "auto_review";
    default_permissions = ":workspace";
    web_search = "live";
    check_for_update_on_startup = false;
    suppress_unstable_features_warning = true;
    tool_output_token_limit = 32768;
    project_doc_max_bytes = 65536;
    project_root_markers = [
      ".git"
      ".jj"
    ];
    tui = {
      notification_condition = "always";
      show_tooltips = false;
      question_esc_back = true;
      terminal_resize_reflow_max_rows = 0;
      status_line = [
        "model-with-reasoning"
        "project-name"
        "context-remaining"
        "five-hour-limit"
        "weekly-limit"
      ];
      keymap = {
        global = {
          open_external_editor = "ctrl-x";
        };
      };
    };
    features = {
      hooks = true;
      prevent_idle_sleep = true;
      multi_agent_v2 = true;
      code_mode = {
        enabled = true;
        default_exec_yield_time_ms = 10000;
      };
    };
    tools = {
      update_plan = {
        enabled = true;
      };
    };
    apps = {
      _default = {
        enabled = true;
        destructive_enabled = true;
        open_world_enabled = true;
        default_tools_approval_mode = "auto";
      };
    };
    desktop = {
      followUpQueueMode = "queue";
      preventSleepWhileRunning = true;
    };
  };
}
