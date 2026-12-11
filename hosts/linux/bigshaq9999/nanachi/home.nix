{
  hjemModule,
  personalModule,
  sharedModule,
}:
{
  pkgs,
  lib,
  ...
}:
{
  imports = [ hjemModule ];

  hjem.users.nanachi = {
    imports = [
      sharedModule
      personalModule
    ];
    rum.programs.ghostty.enable = true;
    rum.programs.yazi.enable = true;
    rum.programs.mpv.enable = true;
    programs = {
      # Keep the pre-XDG profile location used by the original installation
      firefox.configPath = ".mozilla/firefox";
    };

    rum.programs.fastfetch.enable = true;
    rum.programs.nushell.enable = true;
    rum.programs.zsh.enable = true;

    catppuccin = {
      enable = true;
      flavor = "frappe";
      accent = "blue";
    };

    euvlok.home = {
      chromium = {
        enable = true;
        browser = "helium-browser";
      };
      firefox = {
        enable = true;
        floorp.enable = true;
      };
      mitos = {
        enable = true;
        defaultEditor = true;
      };
      nixcord.enable = true;
    };

    packages = lib.attrsets.attrValues {
      inherit (pkgs.stable) telegram-desktop;
    };
  };
}
