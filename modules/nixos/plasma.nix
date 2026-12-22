{
  lib,
  config,
  pkgs,
  ...
}:
let
  catppuccinGtk = pkgs.catppuccin-gtk-fausto.override {
    accent = config.catppuccin.accent;
    flavor = config.catppuccin.flavor;
    size = "compact";
    rimless = true;
  };
  tesseractLang = [
    "pol" # Polish
    "deu" # German
    "eng" # English
    "fra" # French
    "rus" # Russian
    "ukr" # Ukrainian
    "jpn" # Japanese
    "jpn_vert" # Japanese, vertical text
    "chi_sim" # Chinese, simplified
    "chi_sim_vert" # Chinese, simplified vertical text
    "chi_tra" # Chinese, traditional
    "chi_tra_vert" # Chinese, traditional vertical text
    "osd" # Orientation and script detection
    "kor" # Korean
    "kor_vert" # Korean, vertical text
    "spa" # Spanish
    "ita" # Italian
    "nld" # Dutch
    "ces" # Czech
    "slk" # Slovak
    "por" # Portuguese
    "tur" # Turkish
    "aze" # Azerbaijani, Latin script
    "aze_cyrl" # Azerbaijani, Cyrillic script
    "yid" # Yiddish
    "heb" # Hebrew
    "ara" # Arabic
    "fas" # Persian/Farsi
  ];
  kokoImageMimeTypes = [
    "image/apng"
    "image/avif"
    "image/avif-sequence"
    "image/bmp"
    "image/gif"
    "image/heic"
    "image/heif"
    "image/jpeg"
    "image/jxl"
    "image/png"
    "image/svg+xml"
    "image/svg+xml-compressed"
    "image/tiff"
    "image/vnd.microsoft.icon"
    "image/webp"
    "image/x-bmp"
    "image/x-eps"
    "image/x-icns"
    "image/x-ico"
    "image/x-png"
    "image/x-portable-bitmap"
    "image/x-portable-graymap"
    "image/x-portable-pixmap"
    "image/x-psd"
    "image/x-tga"
    "image/x-webp"
    "image/x-xbitmap"
    "image/x-xpixmap"
    "image/xpm"
  ];
in
{

  options.euvlok.nixos.plasma.enable = lib.options.mkEnableOption "KDE Plasma";

  config = lib.modules.mkIf config.euvlok.nixos.plasma.enable {
    euvlok.nixos.gui.enable = lib.modules.mkDefault true;
    qt.platformTheme = "kde";

    # Plasma's kde-mimeapps.list points image types at excluded Gwenview.
    xdg.mime.defaultApplications = lib.attrsets.genAttrs kokoImageMimeTypes (
      _: lib.modules.mkDefault "org.kde.koko.desktop"
    );
    programs = {
      kdeconnect.enable = true;
      kde-pim = {
        kmail = lib.modules.mkDefault false;
        kontact = lib.modules.mkDefault false;
      };
    };

    services = {
      displayManager.plasma-login-manager.enable = true;
      displayManager.defaultSession = "plasma";
      desktopManager.plasma6.enable = true;
    };

    systemd.user.services = {
      kde-baloo = {
        overrideStrategy = "asDropin";
        environment.QT_QPA_PLATFORM = "offscreen";
      };
    };

    environment = {
      etc."xdg/kwiterminalrc" = lib.modules.mkIf config.catppuccin.enable {
        text = ''
          [Appearance]
          ColorScheme=konsole:catppuccin-${config.catppuccin.flavor}.colorscheme
        '';
      };

      plasma6.excludePackages = [
        pkgs.kdePackages.gwenview
        pkgs.kdePackages.spectacle
      ];

      systemPackages =
        lib.attrsets.attrValues {
          inherit (pkgs)
            adwaita-icon-theme
            darkly
            dconf-editor # if not declaratively
            drawy
            haruna
            kwi
            tesseract
            ;
          spectacle = pkgs.kdePackages.spectacle.override { tesseractLanguages = tesseractLang; };
          skanpage = pkgs.kdePackages.skanpage.override { tesseractLanguages = tesseractLang; };
          inherit (pkgs.kdePackages)
            alligator
            arianna
            filelight
            kalk
            kasts
            kclock
            keepsecret
            keysmith
            kjournald
            koko
            krdc
            krecorder
            kweather
            marknote

            kio-gdrive
            kio-zeroconf
            kdesdk-thumbnailers # Thumbnails

            # Accounts
            accounts-qt
            kaccounts-integration
            kaccounts-providers
            signond
            ;
        }
        ++ lib.lists.optionals config.catppuccin.enable [
          catppuccinGtk
          pkgs.catppuccin-konsole
          (pkgs.catppuccin-kde.override {
            accents = [ config.catppuccin.accent ];
            flavour = [ config.catppuccin.flavor ];
            winDecStyles = [ "classic" ];
          })
        ];
    };
  };
}
