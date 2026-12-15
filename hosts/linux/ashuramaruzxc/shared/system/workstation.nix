{
  lib,
  pkgs,
  ...
}:
{
  environment.localBinInPath = true;
  environment.sessionVariables = {
    XDG_DATA_HOME = "\${HOME}/.local/share";
    XDG_CACHE_HOME = "\${HOME}/.cache";
    XDG_CONFIG_HOME = "\${HOME}/.config";
    XDG_STATE_HOME = "\${HOME}/.local/state";
    XDG_DATA_DIRS = [ "\${HOME}/.local/share/.icons" ];
  };

  euvlok.nixos.locale = {
    enable = true;
    timeZone = "Europe/Warsaw";
    extraLocaleSettings = {
      LC_MEASUREMENT = "pl_PL.UTF-8";
      LC_MONETARY = "pl_PL.UTF-8";
      LC_TIME = "pl_PL.UTF-8";
      LC_PAPER = "pl_PL.UTF-8";
      LC_ADDRESS = "pl_PL.UTF-8";
      LC_TELEPHONE = "pl_PL.UTF-8";
    };
  };

  i18n = {
    extraLocales = [
      "pl_PL.UTF-8/UTF-8"
      "uk_UA.UTF-8/UTF-8"
      "ru_RU.UTF-8/UTF-8"
      "ja_JP.UTF-8/UTF-8"
      "fr_FR.UTF-8/UTF-8"
    ];
    inputMethod = {
      enable = true;
      type = "fcitx5";
      fcitx5 = {
        waylandFrontend = true;
        addons = lib.attrsets.attrValues {
          inherit (pkgs) fcitx5-gtk fcitx5-mozc;
        };
      };
    };
  };

  fonts.fontconfig.defaultFonts = {
    monospace = [ "Maple Mono NF CN" ];
    sansSerif = [
      "Atkinson Hyperlegible Next"
      "Noto Sans"
      "Noto Sans CJK JP"
    ];
    serif = [
      "Noto Nerd Font"
      "Noto Serif"
      "Noto Serif CJK JP"
    ];
    emoji = [ "Noto Color Emoji" ];
  };
}
