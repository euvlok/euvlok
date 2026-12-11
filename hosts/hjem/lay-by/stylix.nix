{
  config,
  lib,
  osConfig,
  pkgs,
  stylixInput,
  ...
}@args:
let
  inherit (osConfig.lib.stylix) colors;
  hex = colors.withHashtag;
  inherit (osConfig.stylix) cursor fonts image;
  target = path: stylixInput + ("/modules/" + path);
  profile = "/etc/profiles/per-user/${config.user}";
  themeName = "adw-gtk3";
  gtkCss = colors {
    template = target "gtk/gtk.css.mustache";
    extension = ".css";
  };
  sourceStyle = colors {
    template = target "gtksourceview/template.xml.mustache";
    extension = ".xml";
  };
  gnomeTheme = pkgs.callPackage (target "gnome/theme.nix") {
    inherit colors;
    inherit (stylixInput) inputs;
  };
  gnomeExtension = pkgs.gnomeExtensions.user-themes;
  cursorIndex = pkgs.writeTextFile {
    name = "default-cursor-theme";
    destination = "/share/icons/default/index.theme";
    text = ''
      [Icon Theme]
      Name=Default
      Comment=Default Cursor Theme
      Inherits=${cursor.name}
    '';
  };
  qtSettings = lib.generators.toINI { } {
    Appearance = {
      custom_palette = true;
      standard_dialogs = "default";
      style = "kvantum";
    };
    Fonts = {
      fixed = ''"${fonts.monospace.name},${toString fonts.sizes.applications}"'';
      general = ''"${fonts.sansSerif.name},${toString fonts.sizes.applications}"'';
    };
  };
  blenderTheme = pkgs.writeText "stylix-blender.xml" (
    let
      body =
        file: args: (import (target "blender/${file}-theme.nix") args).stylix.targets.blender.themeBody;
    in
    "<bpy>\n" + body "color" { inherit colors; } + body "font" { inherit fonts; } + "</bpy>\n"
  );
  xcolors = map (i: hex."base0${lib.trivial.toHexString i}") [
    0
    8
    11
    10
    13
    14
    12
    5
    2
    8
    11
    10
    13
    14
    12
    7
    9
    15
    1
    2
    4
    6
  ];
  qtPath =
    prefix:
    lib.concatMapStringsSep ":" (qt: "${profile}/${qt.qtbase.${prefix}}") [
      pkgs.qt5
      pkgs.qt6
    ];
  gtk = config.rum.misc.gtk.settings;
  dconfSettings = pkgs.writeText "stylix-desktop.ini" (
    lib.generators.toDconfINI {
      "org/gnome/desktop/interface" = {
        color-scheme = "prefer-dark";
        gtk-theme = gtk.theme-name;
        icon-theme = gtk.icon-theme-name;
        cursor-theme = gtk.cursor-theme-name;
        cursor-size = lib.gvariant.mkInt32 gtk.cursor-theme-size;
        inherit (gtk) font-name;
        document-font-name = "${fonts.serif.name} ${toString (fonts.sizes.applications - 1)}";
        monospace-font-name = "${fonts.monospace.name} ${toString fonts.sizes.applications}";
      };
      "org/gnome/desktop/background" = {
        picture-uri = "file://${image}";
        picture-uri-dark = "file://${image}";
        picture-options =
          {
            fill = "zoom";
            fit = "scaled";
            stretch = "stretched";
            center = "centered";
          }
          .${osConfig.stylix.imageScalingMode} or "zoom";
        color-shading-type = "solid";
      };
      "org/gnome/shell/extensions/user-theme".name = "Stylix";
      "org/gnome/eog/view".background-color = colors.withHashtag.base00;
      "org/gnome/TextEditor".style-scheme = "stylix";
    }
  );
in
{
  imports = [
    ./stylix-apps.nix
    ./stylix-plasma.nix
  ];
  rum.misc.gtk = {
    enable = true;
    packages = [
      pkgs.adw-gtk3
      pkgs.papirus-icon-theme
      pkgs.kdePackages.breeze-gtk
    ];
    settings = {
      theme-name = themeName;
      font-name = "${fonts.sansSerif.name} ${toString fonts.sizes.applications}";
      icon-theme-name = "Papirus-Dark";
      cursor-theme-name = "Breeze-Dark";
      cursor-theme-size = cursor.size;
    };
  };
  packages = fonts.packages ++ [
    cursor.package
    cursorIndex
    gnomeExtension
    pkgs.libsForQt5.qt5ct
    pkgs.kdePackages.qt6ct
    pkgs.libsForQt5.qtstyleplugin-kvantum
    pkgs.kdePackages.qtstyleplugin-kvantum
  ];
  environment.sessionVariables = {
    QT_QPA_PLATFORMTHEME = "qt5ct";
    QT_STYLE_OVERRIDE = "kvantum";
    QT_PLUGIN_PATH = "${qtPath "qtPluginPrefix"}\${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}";
    QML2_IMPORT_PATH = "${qtPath "qtQmlPrefix"}\${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}";
    XCURSOR_THEME = cursor.name;
    XCURSOR_SIZE = cursor.size;
    XCURSOR_PATH = "${profile}/share/icons\${XCURSOR_PATH:+:$XCURSOR_PATH}";
  };
  files = {
    ".icons/default/index.theme".source = "${cursorIndex}/share/icons/default/index.theme";
    ".icons/${cursor.name}".source = "${cursor.package}/share/icons/${cursor.name}";
    ".themes/${themeName}".source = pkgs.runCommandLocal "flatpak-gtk-theme" { } ''
      cp -rL ${pkgs.adw-gtk3}/share/themes/${themeName} "$out"
      chmod -R u+w "$out"
      for version in 3 4; do
        mkdir -p "$out/gtk-$version.0"
        cat ${gtkCss} >> "$out/gtk-$version.0/gtk.css"
      done
    '';
    ".Xresources".text = ''
      *.faceName: ${fonts.monospace.name}
      *.faceSize: ${toString fonts.sizes.terminal}
      *.renderFont: true
      *foreground: ${hex.base05}
      *background: ${hex.base00}
      *cursorColor: ${hex.base05}
      Xcursor.theme: ${cursor.name}
      Xcursor.size: ${toString cursor.size}
    ''
    + lib.concatStringsSep "\n" (lib.imap0 (i: c: "*color${toString i}: ${c}") xcolors)
    + "\n";
  };
  xdg.data.files = {
    "icons/default/index.theme".source = "${cursorIndex}/share/icons/default/index.theme";
    "icons/${cursor.name}".source = "${cursor.package}/share/icons/${cursor.name}";
    "gedit/styles/stylix.xml".source = sourceStyle;
    "themes/Stylix/gnome-shell/gnome-shell.css".source =
      "${gnomeTheme}/share/gnome-shell/gnome-shell.css";
    "flatpak/overrides/global".text = ''
      [Context]
      filesystems=${config.directory}/.themes/${themeName}:ro

      [Environment]
      GTK_THEME=${themeName}
    '';
  }
  //
    lib.genAttrs
      (map (v: "gtksourceview-${v}/styles/stylix.xml") [
        "2.0"
        "3.0"
        "4"
        "5"
      ])
      (_: {
        source = sourceStyle;
      });
  xdg.config.files =
    osConfig.stylix.generated.fileTree
    // {
      "gtk-3.0/gtk.css".source = gtkCss;
      "gtk-4.0/gtk.css".source = gtkCss;
      "Kvantum/Base16Kvantum/Base16Kvantum.kvconfig".source = colors {
        template = target "qt/kvconfig.mustache";
        extension = ".kvconfig";
      };
      "Kvantum/Base16Kvantum/Base16Kvantum.svg".source = colors {
        template = target "qt/kvantum.svg.mustache";
        extension = ".svg";
      };
      "Kvantum/kvantum.kvconfig".text = "[General]\ntheme=Base16Kvantum\n";
      "environment.d/60-qt.conf".text = ''
        QT_QPA_PLATFORMTHEME=qt5ct
        QT_STYLE_OVERRIDE=kvantum
        QT_PLUGIN_PATH=${qtPath "qtPluginPrefix"}
        QML2_IMPORT_PATH=${qtPath "qtQmlPrefix"}
      '';
      "qt5ct/qt5ct.conf".text = qtSettings;
      "qt6ct/qt6ct.conf".text = qtSettings;
      "forge/stylesheet/forge/stylesheet.css".source = colors {
        template = target "forge/stylesheet.css.mustache";
        extension = ".css";
      };
      "gdu/gdu.yaml".text = builtins.toJSON {
        style = {
          selected-row = {
            text-color = hex.base05;
            background-color = hex.base00;
          };
          result-row = {
            number-color = hex.base06;
            directory-color = hex.base02;
          };
          footer = {
            text-color = hex.base05;
            background-color = hex.base00;
            number-color = hex.base06;
          };
          header = {
            text-color = hex.base05;
            background-color = hex.base00;
          };
        };
      };
      "fontconfig/conf.d/10-nix-user-fonts.conf".text = ''
        <?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "fonts.dtd">
        <fontconfig>
          <include ignore_missing="yes">${profile}/etc/fonts/conf.d</include>
          <include ignore_missing="yes">${profile}/etc/fonts/fonts.conf</include>
          <dir>${profile}/lib/X11/fonts</dir><dir>${profile}/share/fonts</dir>
        </fontconfig>
      '';
      "fontconfig/conf.d/52-default-fonts.conf".text = ''
        <?xml version="1.0"?><!DOCTYPE fontconfig SYSTEM "fonts.dtd">
        <fontconfig>
          ${lib.concatMapStrings
            (
              k:
              ''<alias binding="same"><family>${
                if k == "sansSerif" then "sans-serif" else k
              }</family><prefer><family>${fonts.${k}.name}</family></prefer></alias>''
            )
            [
              "serif"
              "sansSerif"
              "monospace"
              "emoji"
            ]
          }
        </fontconfig>
      '';
      "autostart/stylix-activate-gnome.desktop".text = ''
        [Desktop Entry]
        Type=Application
        Name=Stylix: enable User Themes extension for GNOME Shell
        OnlyShowIn=GNOME;
        Exec=gnome-extensions enable ${gnomeExtension.extensionUuid}
      '';
      "hypr/hyprpaper.conf".text = ''
        splash = false
        wallpaper {
          monitor =
          path = ${image}
        }
      '';
    }
    //
      lib.genAttrs
        (map (v: "blender/${v}/scripts/presets/interface_theme/Stylix.xml") [
          "3.0"
          "3.1"
          "3.2"
          "3.3"
          "3.4"
          "3.5"
          "3.6"
          "4.0"
          "4.1"
          "4.2"
          "4.3"
          "4.4"
          "4.5"
        ])
        (_: {
          source = blenderTheme;
        });
  systemd.services.hyprpaper = {
    description = "Hyprpaper";
    after = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    wantedBy = [ "graphical-session.target" ];
    unitConfig.ConditionEnvironment = "WAYLAND_DISPLAY";
    restartTriggers = [ config.xdg.config.files."hypr/hyprpaper.conf".source ];
    serviceConfig = {
      ExecStart = lib.meta.getExe pkgs.hyprpaper;
      Restart = "always";
      RestartSec = 10;
    };
  };
  euvlok.home.activation =
    (import ../../../modules/hjem/wm/on-change.nix args) "gnome-shell-theme" [ gnomeTheme ] ''
      if [[ "''${XDG_CURRENT_DESKTOP:-}" == *GNOME* ]] && command -v gnome-extensions >/dev/null; then
        gnome-extensions disable ${lib.escapeShellArg gnomeExtension.extensionUuid}
        gnome-extensions enable ${lib.escapeShellArg gnomeExtension.extensionUuid}
      fi
    ''
    + ''
      # Avoid gvfsd-fuse startup before the graphical session exists
      if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
        GIO_USE_VFS=local ${pkgs.dconf}/bin/dconf load / < ${dconfSettings}
      else
        GIO_USE_VFS=local ${pkgs.dbus}/bin/dbus-run-session --dbus-daemon=${pkgs.dbus}/bin/dbus-daemon -- ${pkgs.dconf}/bin/dconf load / < ${dconfSettings}
      fi
      if [ -n "''${DISPLAY:-}" ]; then
        ${pkgs.xrdb}/bin/xrdb -merge "$HOME/.Xresources"
      fi
    '';
}
