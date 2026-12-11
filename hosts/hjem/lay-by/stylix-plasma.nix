{
  osConfig,
  lib,
  pkgs,
  ...
}:
let
  inherit (osConfig.lib.stylix) colors;
  inherit (osConfig.stylix) fonts cursor image;
  colorschemeSlug = lib.concatStrings (
    lib.filter lib.isString (builtins.split "[^a-zA-Z]" colors.scheme)
  );
  colorEffect = {
    ColorEffect = 0;
    ColorAmount = 0;
    ContrastEffect = 1;
    ContrastAmount = 0.5;
    IntensityEffect = 0;
    IntensityAmount = 0;
  };

  rgb = lib.attrsets.genAttrs (map (i: "base0${lib.trivial.toHexString i}") (lib.lists.range 0 15)) (
    name:
    lib.strings.concatMapStringsSep "," (channel: colors."${name}-rgb-${channel}") [
      "r"
      "g"
      "b"
    ]
  );

  kdecolors = {
    BackgroundNormal = rgb.base00;
    BackgroundAlternate = rgb.base01;
    DecorationFocus = rgb.base0D;
    DecorationHover = rgb.base0D;
    ForegroundNormal = rgb.base05;
    ForegroundActive = rgb.base05;
    ForegroundInactive = rgb.base05;
    ForegroundLink = rgb.base05;
    ForegroundVisited = rgb.base05;
    ForegroundNegative = rgb.base08;
    ForegroundNeutral = rgb.base0D;
    ForegroundPositive = rgb.base0B;
  };

  colorscheme = {
    General = {
      ColorScheme = colorschemeSlug;
      Name = colors.scheme;
    };

    "ColorEffects:Disabled" = colorEffect;
    "ColorEffects:Inactive" = colorEffect;

    "Colors:Window" = kdecolors;
    "Colors:View" = kdecolors;
    "Colors:Button" = kdecolors;
    "Colors:Tooltip" = kdecolors;
    "Colors:Complementary" = kdecolors;
    "Colors:Selection" = kdecolors // {
      BackgroundNormal = rgb.base0D;
      BackgroundAlternate = rgb.base0D;
      ForegroundNormal = rgb.base00;
      ForegroundActive = rgb.base00;
      ForegroundInactive = rgb.base00;
      ForegroundLink = rgb.base00;
      ForegroundVisited = rgb.base00;
    };

    WM = {
      activeBlend = rgb.base0A;
      activeBackground = rgb.base00;
      activeForeground = rgb.base05;
      inactiveBlend = rgb.base03;
      inactiveBackground = rgb.base00;
      inactiveForeground = rgb.base05;
    };
  };

  wallpaper =
    pkgs.runCommandLocal "stylix-kde-wallpaper" { nativeBuildInputs = [ pkgs.imagemagick ]; }
      ''
        mkdir -p "$out/contents/images"
        magick ${image} -thumbnail 400x250 "$out/contents/screenshot.png"
        dimensions=$(magick identify -ping -format '%wx%h' ${image})
        magick ${image} "$out/contents/images/$dimensions.png"
        cat > "$out/metadata.json" <<'EOF'
        ${builtins.toJSON {
          KPlugin = {
            Id = "stylix";
            Name = "Stylix";
          };
        }}
        EOF
      '';
  desktopFont = "${fonts.sansSerif.name},${toString fonts.sizes.desktop},-1,5,50,0,0,0,0,0";
  # Defaults belong on the config search path, not over mutable user files
  configDir = pkgs.runCommandLocal "stylix-kde-config" { } ''
    mkdir "$out"
    cat > "$out/kcminputrc" <<'EOF'
    [Mouse]
    cursorSize[$i]=${toString cursor.size}
    cursorTheme[$i]=${cursor.name}
    EOF
    cat > "$out/kded5rc" <<'EOF'
    [Module-gtkconfig][$i]
    autoload=false
    EOF
    cat > "$out/kdeglobals" <<'EOF'
    [KDE]
    LookAndFeelPackage[$i]=stylix
    [General]
    font[$i]=${fonts.sansSerif.name},${toString fonts.sizes.applications},-1,5,50,0,0,0,0,0
    fixed[$i]=${fonts.monospace.name},${toString fonts.sizes.terminal},-1,5,50,0,0,0,0,0
    ${lib.concatMapStringsSep "\n" (k: "${k}[$i]=${desktopFont}") [
      "desktopFont"
      "menuFont"
      "taskbarFont"
      "toolBarFont"
      "smallestReadableFont"
    ]}
    [WM]
    activeFont[$i]=${desktopFont}
    [UiSettings]
    ColorScheme=${colorschemeSlug}
    EOF
  '';
  applyTheme = pkgs.writeShellScript "stylix-kde-apply" ''
    export QT_QPA_PLATFORM=minimal
    if command -v plasma-apply-lookandfeel >/dev/null; then
      plasma-apply-lookandfeel --apply stylix || echo 'Cannot apply the theme outside a Plasma session' >&2
    fi
    if command -v plasma-apply-wallpaperimage >/dev/null; then
      plasma-apply-wallpaperimage ${wallpaper} || echo 'Cannot set wallpaper outside a Plasma session' >&2
    fi
  '';
in
{
  environment.sessionVariables.XDG_CONFIG_DIRS = "${configDir}:\${XDG_CONFIG_DIRS:-/etc/xdg}";
  xdg.data.files = {
    "color-schemes/${colorschemeSlug}.colors".text = lib.generators.toINI { } colorscheme;
    "wallpapers/stylix".source = wallpaper;
    "plasma/look-and-feel/stylix/metadata.json".text = builtins.toJSON {
      KPlugin = {
        Id = "stylix";
        Name = "Stylix";
        Description = "Generated from your Stylix configuration";
        ServiceTypes = [ "Plasma/LookAndFeel" ];
        Website = "https://redirect.github.com/nix-community/stylix";
      };
      KPackageStructure = "Plasma/LookAndFeel";
    };
    "plasma/look-and-feel/stylix/contents/defaults".text = ''
      [kwinrc][org.kde.kdecoration2]
      library=org.kde.breeze
      theme=
      [plasmarc][Theme]
      name=default
      [kdeglobals][KDE]
      widgetStyle=Breeze
      [kdeglobals][General]
      ColorScheme=${colorschemeSlug}
      [Wallpaper]
      Image=stylix
    '';
  };
  xdg.config.files."autostart/stylix-activate-kde.desktop".text = ''
    [Desktop Entry]
    Type=Application
    Name=Stylix: activate KDE theme
    X-KDE-AutostartScript=true
    Exec=${applyTheme}
  '';
  euvlok.home.activation = toString applyTheme;
}
