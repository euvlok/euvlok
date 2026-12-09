{
  lib,
  config,
  osConfig ? null,
  ...
}:
{
  programs.nixcord.quickCss = lib.strings.optionalString config.catppuccin.enable ''
    /* ----- CATPPUCCIN THEME ----- */
    @import url("https://catppuccin.github.io/discord/dist/catppuccin-${config.catppuccin.flavor}-${config.catppuccin.accent}.theme.css")
      (prefers-color-scheme: dark);
    @import url("https://catppuccin.github.io/discord/dist/catppuccin-${config.catppuccin.flavor}-${config.catppuccin.accent}.theme.css")
      (prefers-color-scheme: light);
  '';
  programs.nixcord.config.enableReactDevtools = true;
  programs.nixcord.config.plugins = {
    betterSessions.enable = true;
    consoleJanitor.disableSpotifyLogger = true;
    copyEmojiMarkdown.enable = true;
    messageLinkEmbeds.enable = true;
    # moreCommands.enable = true;
    # moreKaomoji.enable = true;
    reverseImageSearch.enable = true;
    roleColorEverywhere.enable = true;
    viewRaw.enable = true;
  };

  # Sunbird plugins for Phoenix; it does not read Vencord's settings
  euvlok.home.nixcord.sunbird.plugins = [
    "reverse-image-search"
    "view-raw"
  ];
  programs.nixcord.discord.commandLineArgs = lib.lists.optionals (
    osConfig != null && osConfig.networking.hostName == "unsigned-int32"
  ) [ "--enable-blink-features=MiddleClickAutoscroll" ];
}
