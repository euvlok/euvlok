{ pkgs, lib, ... }:
{
  # Shared by NixOS and nix-darwin hosts
  fonts.packages =
    lib.attrsets.attrValues {
      inherit (pkgs)
        anonymous-pro-fonts
        atkinson-hyperlegible-next
        cascadia-code
        eb-garamond
        font-awesome
        fraunces
        inter
        ipafont
        liberation_ttf
        libre-baskerville
        migmix
        monocraft
        noto-fonts
        noto-fonts-cjk-sans
        noto-fonts-cjk-serif
        noto-fonts-color-emoji
        plus-jakarta-sans
        powerline-symbols
        public-sans
        recursive
        roboto
        roboto-mono
        source-code-pro
        source-han-sans
        source-sans
        source-serif
        spectral
        terminus_font
        twemoji-color-font
        ubuntu-classic
        wqy_zenhei
        ;
      erewhon = pkgs.runCommand "erewhon" { } ''
        install -Dm444 -t "$out/share/fonts/opentype" \
          ${pkgs.texlivePackages.erewhon.tex}/fonts/opentype/public/erewhon/Erewhon-*.otf
      '';
      erewhon-math = pkgs.runCommand "erewhon-math" { } ''
        install -Dm444 -t "$out/share/fonts/opentype" \
          ${pkgs.texlivePackages.erewhon-math.tex}/fonts/opentype/public/erewhon-math/Erewhon-Math*.otf
      '';
      ibm-plex-mono = pkgs.ibm-plex.mono;
      ibm-plex-sans = pkgs.ibm-plex.sans;
      maple-mono = pkgs.maple-mono.NF-CN;
      mplus = pkgs.mplus-outline-fonts.githubRelease;
      # Install only Newsreader rather than pulling the full google-fonts repo
      newsreader = pkgs.runCommand "newsreader" { } ''
        install -Dm444 -t "$out/share/fonts/truetype" \
          ${
            pkgs.fetchFromGitHub {
              owner = "productiontype";
              repo = "Newsreader";
              rev = "cfcb4f7af0e52c25e8df2a2431814c8e5fe2e155";
              hash = "sha256-5F0ledn6NwrgRxHIILFzU6jm3JvXg9P2rO0M45gOPBQ=";
            }
          }/fonts/variable/ttf/*.ttf
      '';
      # Extract OpenType faces only to avoid duplicate TeX Live Type 1 files
      nimbus-sans = pkgs.runCommand "nimbus-sans" { } ''
        install -Dm444 -t "$out/share/fonts/opentype" \
          ${pkgs.texlivePackages.nimbus15.tex}/fonts/opentype/public/nimbus15/zhv-*.otf
      '';
      tex-gyre-heros = pkgs.tex-gyre.heros;
      xcharter = pkgs.runCommand "xcharter" { } ''
        install -Dm444 -t "$out/share/fonts/opentype" \
          ${pkgs.texlivePackages.xcharter.tex}/fonts/opentype/public/xcharter/XCharter-*.otf
      '';
      inherit (pkgs.nerd-fonts)
        _0xproto
        agave
        blex-mono
        departure-mono
        fira-code
        hack
        inconsolata
        inconsolata-lgc
        iosevka
        iosevka-term
        jetbrains-mono
        lilex
        meslo-lg
        monaspace
        noto
        recursive-mono
        ubuntu
        ubuntu-mono
        ubuntu-sans
        zed-mono
        ;
    }
    ++ lib.lists.optionals pkgs.stdenvNoCC.hostPlatform.isLinux [ pkgs.corefonts ];
  fonts.fontDir.enable = lib.modules.mkIf pkgs.stdenvNoCC.hostPlatform.isLinux true;
}
