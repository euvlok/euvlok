{
  programs.nixcord.config.enableReactDevtools = true;
  programs.nixcord.config.plugins = {
    clearUrls.enable = true;
    consoleJanitor.disableSpotifyLogger = true;
    expressionManager.enable = true;
    imageZoom.enable = true;
    implicitRelationships.enable = true;
    noMosaic.enable = true;
    noOnboardingDelay.enable = true;
    noTypingAnimation.enable = true;
    openInApp.enable = true;
    showHiddenChannels.enable = true;
    spotifyCrack.enable = true;
    silentTyping.enable = true;
    whoReacted.enable = true;
    colorSighted.enable = true;
    messageClickActions.enable = true;
  };

  programs.nixcord.discord.phoenix.sunbird.config.plugins = {
    clear-urls.enable = true;
    silent-typing.enable = true;
    spotify-tweaks.enable = true;
    taptap.enable = true;
  };
  programs.nixcord.config.themeLinks = [
    "https://raw.githubusercontent.com/DiscordStyles/HorizontalServerList/deploy/HorizontalServerList.theme.css"
  ];
}
