{
  programs.raycast.configuration.settings = {
    disableAi = true;
    appAliases = [
      {
        names = [ "Antigravity" ];
        alias = "gemini";
        fallbackPath = "/Applications/Antigravity.app";
      }
      {
        names = [ "ChatGPT" ];
        alias = "codex";
        fallbackPath = "/Applications/ChatGPT.app";
      }
    ];
  };
}
