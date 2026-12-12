{ config, lib, ... }:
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
    reverseImageSearch.enable = true;
    roleColorEverywhere.enable = true;
    viewRaw.enable = true;
  };

  programs.nixcord.discord.phoenix.sunbird.config.plugins = {
    reverse-image-search.enable = true;
    view-raw.enable = true;
  };
}
