{
  lib,
  config,
  pkgs,
  ...
}:
{
  options.euvlok.home.nixcord.basePlugins.enable =
    lib.options.mkEnableOption "shared Nixcord plugin set"
    // {
      default = config.euvlok.home.nixcord.enable;
    };

  config = lib.modules.mkIf config.euvlok.home.nixcord.basePlugins.enable {
    programs.nixcord.config.plugins = {
      alwaysExpandRoles.enable = true;
      betterGifPicker.enable = true;
      biggerStreamPreview.enable = true;
      disableCallIdle.enable = true;
      dontRoundMyTimestamps.enable = true;
      fixCodeblockGap.enable = true;
      forceOwnerCrown.enable = true;
      serverInfo.enable = true;
      themeAttributes.enable = true;
      unlockedAvatarZoom.enable = true;
      vencordToolbox.enable = true;
      viewIcons.enable = true;
      messageLogger = {
        enable = true;
        collapseDeleted = true;
        ignoreSelf = true;
        ignoreBots = true;
      };
    };
    programs.nixcord.discord.phoenix.sunbird.config.plugins = {
      always-expand-roles.enable = true;
      # Sunbird only hooks the user context menu on x86-64
      bigger-stream-preview = lib.modules.mkIf pkgs.stdenvNoCC.hostPlatform.isx86_64 {
        enable = true;
      };
      disable-call-idle.enable = true;
      message-logger = {
        enable = true;
        inherit (config.programs.nixcord.config.plugins.messageLogger) ignoreSelf ignoreBots;
      };
      view-icons.enable = true;
    };
  };
}
