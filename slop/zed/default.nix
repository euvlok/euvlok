{
  config,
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
    userSettings = lib.attrsets.recursiveUpdate (lib.trivial.importJSON ./settings.json) {
      agent = lib.attrsets.optionalAttrs config.euvlok.home.codex.enable {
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
      };
    };
  };
}
