{ pkgs, lib, ... }:
let
  inherit (pkgs.stdenvNoCC.hostPlatform) isLinux;
in
{
  # Shared by NixOS and nix-darwin hosts
  fonts = {
    packages =
      lib.attrsets.attrValues {
        inherit (pkgs)
          atkinson-hyperlegible-next
          eb-garamond
          fraunces
          inter
          ipafont
          liberation_ttf
          libre-baskerville
          migmix
          monocraft
          noto-fonts
          noto-fonts-cjk-sans-static
          noto-fonts-cjk-serif-static
          noto-fonts-color-emoji
          plus-jakarta-sans
          public-sans
          source-sans
          source-serif
          spectral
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
          iosevka
          lilex
          monaspace
          noto
          recursive-mono
          zed-mono
          ;
      }
      ++ lib.lists.optionals isLinux [
        pkgs.corefonts
        pkgs.dejavu_fonts
      ];
  }
  // lib.attrsets.optionalAttrs isLinux {
    # Avoid variable CJK fonts, gyre-fonts, freefont, and unifont from defaults
    enableDefaultPackages = false;
    fontDir.enable = true;
  };
}
