{
  hjemModule,
  personalModule,
  raycast,
  sharedModule,
}:
{ lib, pkgs, ... }:
{
  imports = [ hjemModule ];

  hjem.users.faputa = {
    imports = [
      sharedModule
      personalModule
      (lib.modules.importApply ../../../../modules/hjem/gui/raycast.nix {
        avatarId = "97749920";
        fallbackName = "nanachi-gh";
        inherit raycast;
      })
    ];

    sops.defaultSopsFile = ../../../../secrets/bigshaq9999.yaml;

    catppuccin = {
      enable = true;
      flavor = "frappe";
      accent = "rosewater";
    };

    rum.programs.fastfetch.enable = true;
    rum.programs.ghostty.enable = true;
    rum.programs.mpv.enable = true;
    programs.nh.enable = true;
    euvlok.home = {
      antigravity-cli.enable = true;
      claude-code.enable = true;
      codex.enable = true;
      chromium = {
        enable = true;
        browser = "helium-browser";
      };
      firefox = {
        enable = true;
        acceptedLanguages = [
          "en-US"
          "en"
          "vi"
          "ja"
          "fr"
          "ru"
        ];
        languagePacks = [
          "en-US"
          "vi"
          "ja"
          "fr"
          "ru"
        ];
        zen-browser.enable = true;
      };
      mitos.enable = true;
      nixcord.enable = true;
      languages = {
        # cpp.enable = true;
        # csharp.enable = true;
        # csharp.version = "8";
        go.enable = true;
        # haskell.enable = true;
        java.enable = true;
        java.version = "25";
        javascript.enable = true;
        kotlin.enable = true;
        lisp.enable = true;
        lua.enable = true;
        python.enable = true;
        ruby.enable = true;
        # rust.enable = true;
        scala.enable = true;
      };
    };

    packages = lib.attrsets.attrValues {
      inherit (pkgs)
        # Make macos useful
        alt-tab-macos
        ice-bar
        iina
        iterm2
        stats
        shottr
        ;

      # SNS
      inherit (pkgs) signal-desktop;

      # Utilities
      inherit (pkgs)
        chatgpt
        qbittorrent
        anki-bin # Japenis
        audacity
        # gimp # Image editing
        inkscape # Vector graphics
        yubikey-manager # OTP
        ;

      inherit (pkgs.eupkgs)
        helium-browser
        opencode
        ;

      # Gaming
      inherit (pkgs) prismlauncher rbw;
    };

    programs.btop.enable = true;
    files."Library/Application Support/rbw/config.json".text = builtins.toJSON {
      email = "bigshaq9999@protonmail.com";
      base_url = "https://bitwarden.tenjin-dk.com";
      lock_timeout = 600;
      pinentry = lib.meta.getExe pkgs.pinentry_mac;
    };
  };
}
