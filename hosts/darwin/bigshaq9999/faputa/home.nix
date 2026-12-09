{
  homeManagerModule,
  personalModule,
  raycastModule,
  raycastPackage,
  sharedModule,
}:
{
  pkgs,
  lib,
  ...
}:
{
  imports = [ homeManagerModule ];

  home-manager = {
    useUserPackages = true;
    useGlobalPkgs = true;
    sharedModules = [
      sharedModule
      personalModule
    ];
  };

  home-manager.users.faputa =
    { ... }:
    {
      imports = [
        { home.stateVersion = "26.11"; }
        (lib.modules.importApply ../../../../modules/hm/gui/raycast.nix {
          avatarId = "97749920";
          fallbackName = "nanachi-gh";
          inherit raycastModule raycastPackage;
        })
      ]
      ++ [
        {
          catppuccin = {
            enable = true;
            flavor = "frappe";
            accent = "rosewater";
          };
        }
      ]
      ++ [
        { sops.defaultSopsFile = ../../../../secrets/bigshaq9999.yaml; }
      ]
      ++ [
        {
          programs.fastfetch.enable = true;
          programs.ghostty.enable = true;
          programs.mpv.enable = true;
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
            # yazi.enable = true;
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
        }
      ]
      ++ [
        {
          home.packages = lib.attrsets.attrValues {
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
            inherit (pkgs) prismlauncher;
          };
        }
      ]
      ++ [
        {
          programs = {
            rbw = {
              enable = true;
              settings = {
                email = "bigshaq9999@protonmail.com";
                base_url = "https://bitwarden.tenjin-dk.com";
                lock_timeout = 600;
                pinentry = pkgs.pinentry_mac;
              };
            };
            btop.enable = true;
          };
        }
      ];
    };
}
