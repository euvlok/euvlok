{
  programs.raycast.configuration.settings = {
    disableAi = true;
    appAliases = [
      {
        names = [ "ChatGPT" ];
        alias = "codex";
        fallbackPath = "/Applications/ChatGPT.app";
      }
    ];
  };
}
