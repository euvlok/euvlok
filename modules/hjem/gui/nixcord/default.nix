{ euvlokInputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Vencord takes these as JavaScript patterns and Sunbird as regex rules
  textReplaceRules = [
    {
      find = "https?:\\/\\/(www\\.)?instagram\\.com\\/[^\\/]+\\/(p|reel)\\/([A-Za-z0-9-_]+)\\/?";
      replace = "https://g.ddinstagram.com/$2/$3";
    }
    {
      find = "https:\\/\\/x\\.com\\/([^\\/]+\\/status\\/[0-9]+)";
      replace = "https://vxtwitter.com/$1";
    }
    {
      find = "https:\\/\\/twitter\\.com\\/([^\\/]+\\/status\\/[0-9]+)";
      replace = "https://vxtwitter.com/$1";
    }
    {
      find = "https:\\/\\/(www\\.)?tiktok\\.com\\/(.*)";
      replace = "https://vxtiktok.com/$2";
    }
    {
      find = "https:\\/\\/(www\\.|old\\.)?reddit\\.com\\/(r\\/[a-zA-Z0-9_]+\\/comments\\/[a-zA-Z0-9_]+\\/[^\\s]*)";
      replace = "https://vxreddit.com/$2";
    }
    {
      find = "https:\\/\\/(www\\.)?pixiv\\.net\\/(.*)";
      replace = "https://phixiv.net/$2";
    }
    {
      find = "https:\\/\\/(?:www\\.|m\\.)?twitch\\.tv\\/twitch\\/clip\\/(.*)";
      replace = "https://clips.fxtwitch.tv/$1";
    }
    {
      find = "https:\\/\\/(?:www\\.)?youtube\\.com\\/(?:watch\\?v=|shorts\\/)([a-zA-Z0-9_-]+)";
      replace = "https://youtu.be/$1";
    }
  ];
in
{
  imports = [
    (lib.modules.importApply ./hjem.nix { inherit (euvlokInputs) nixcord; })
    ./base.nix
    ./sunbird.nix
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
      # Phoenix installs beside the Electron client, and Sunbird carries the
      # plugins that Phoenix can run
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
    euvlok.home.nixcord.sunbird = {
      plugins = [
        "call-timer"
        "fakenitro"
        "no-f1"
        "read-all"
        "text-replace"
        "translate"
        "valid-user"
      ];
      settings = {
        # Vencord's fakeNitro leaves stream quality alone
        fakenitro.enableStreamQualityBypass = false;
        "text-replace".rules = lib.strings.concatStringsSep "\n" (
          map (rule: "/${rule.find}/g=>${rule.replace}") textReplaceRules
        );
      };
    };
  };
}
