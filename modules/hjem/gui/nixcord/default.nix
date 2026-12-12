{ euvlokInputs }:
{
  config,
  euvlokData,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.nixcord;
  inherit (cfg.discord.phoenix) sunbird;
  # Vencord takes these as JavaScript patterns and Sunbird as regex rules
  textReplaceRules = (lib.trivial.importTOML (euvlokData + "/nixcord/replacements.toml")).rules;
in
{
  imports = [
    euvlokInputs.nixcord.hjemModules.nixcord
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
      discord.krisp.enable = true;
      discord.vencord.enable = true;
      discord.phoenix = {
        enable = true;
        sunbird.enable = true;
      };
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
      textReplace.regexRules = textReplaceRules;
      translate.enable = true;
      validReply.enable = true;
      validUser.enable = true;
      volumeBooster.enable = true;
      webScreenShareFixes.enable = true;
    };
    programs.nixcord.discord.phoenix.sunbird.config.plugins = {
      call-timer.enable = true;
      fakenitro = {
        enable = true;
        enableStreamQualityBypass = false;
      };
      no-f1.enable = true;
      read-all.enable = true;
      text-replace = {
        enable = true;
        rules = lib.strings.concatMapStringsSep "\n" (
          rule: "/${rule.find}/g=>${rule.replace}"
        ) textReplaceRules;
      };
      translate.enable = true;
      valid-user.enable = true;
    };

    # Both clients edit their settings between Hjem activations
    files =
      lib.attrsets.genAttrs
        [
          (lib.strings.removePrefix "${config.directory}/" "${cfg.configDir}/settings/settings.json")
          (lib.strings.removePrefix "${config.directory}/" "${sunbird.configDir}/plugins.json")
        ]
        (_: {
          clobber = true;
        });
  };
}
