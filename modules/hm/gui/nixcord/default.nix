{ euvlokInputs }:
{
  config,
  euvlokData,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    euvlokInputs.nixcord.homeModules.nixcord
    ./base.nix
  ];

  options.euvlok.home.nixcord.enable = lib.options.mkEnableOption "Nixcord";

  config = lib.modules.mkIf config.euvlok.home.nixcord.enable {
    assertions = [
      {
        assertion = pkgs.stdenvNoCC.hostPlatform.isx86_64 || pkgs.stdenvNoCC.hostPlatform.isDarwin;
        message = "You cannot use Nixcord (Discord) on aarch64-linux";
      }
    ];
    programs.nixcord = {
      enable = true;
      useGlobalPkgs = true;
      discord.krisp.enable = true;
      discord.vencord.enable = true;
      discord.openASAR.enable = true; # openASAR currently breaks discord on linux. Waiting for upstream patch before re-enabling.
      config.useQuickCss = true;
    };
    programs.nixcord.config.plugins = {
      betterSettings.enable = true;
      betterUploadButton.enable = true;
      callTimer = {
        enable = true;
        format = "human";
      };
      consoleJanitor.enable = true;
      crashHandler.enable = true;
      fakeNitro.enable = true;
      favoriteEmojiFirst.enable = true;
      fixSpotifyEmbeds.enable = true;
      fullSearchContext.enable = true;
      mutualGroupDms.enable = true;
      noDevtoolsWarning.enable = true;
      noF1.enable = true;
      noUnblockToJump.enable = true;
      onePingPerDm.enable = true;
      readAllNotificationsButton.enable = true;
      textReplace.enable = true;
      textReplace.regexRules =
        (lib.trivial.importTOML (euvlokData + "/nixcord/text/replacements.toml")).rules;
      translate.enable = true;
      validReply.enable = true;
      validUser.enable = true;
      volumeBooster.enable = true;
      webScreenShareFixes.enable = true;
    };
  };
}
