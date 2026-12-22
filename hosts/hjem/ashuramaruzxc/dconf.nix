{
  config,
  pkgs,
  lib,
  ...
}:
let
  # Configuration variables
  numWorkspaces = 6;
  defaultFontSize = 11;

  /**
    Generate numbered GNOME keybindings starting at 1

    # Inputs
    `prefix`: Base name of each keybinding
    `super`: Primary modifier in GNOME syntax
    `modifiers`: Additional modifiers in order, or `[]`
    `count`: Number of bindings to generate

    # Type
    ```
    generateKeybindings :: String -> String -> [String] -> Int -> AttrSet
    ```

    # Examples
    :::{.example}
    ## `generateKeybindings` usage example
    ```nix
    generateKeybindings "move-to-workspace" "<Super>" [ "<Shift>" ] 1
    => { move-to-workspace-1 = [ "<Super><Shift>1" ]; }
    ```
    :::
  */
  generateKeybindings =
    prefix: super: modifiers: count:
    lib.attrsets.genAttrs' (lib.lists.range 1 count) (
      number:
      let
        numberString = toString number;
      in
      lib.attrsets.nameValuePair "${prefix}-${numberString}" [
        "${super}${lib.strings.concatStrings modifiers}${numberString}"
      ]
    );

  gtk = config.rum.misc.gtk.settings;
  interface =
    lib.optionalAttrs (gtk ? theme-name) { gtk-theme = gtk.theme-name; }
    // lib.optionalAttrs (gtk ? icon-theme-name) { icon-theme = gtk.icon-theme-name; }
    // lib.optionalAttrs (gtk ? cursor-theme-name) { cursor-theme = gtk.cursor-theme-name; }
    // lib.optionalAttrs (gtk ? cursor-theme-size) {
      cursor-size = lib.gvariant.mkInt32 gtk.cursor-theme-size;
    };
  settings = {
    # App Switcher Configuration
    "org/gnome/shell/app-switcher".current-workspace-only = true;

    # Keyboard & Sound Settings
    "org/gnome/settings-daemon/peripherals/keyboard".bell-mode = "off";
    "org/gnome/desktop/sound".allow-volume-above-100-percent = true;

    # Mouse Configuration
    "org/gnome/desktop/peripherals/mouse".accel-profile = "flat";

    # Interface & Appearance
    "org/gnome/desktop/interface" = interface // {
      clock-format = "24h";
      clock-show-date = true;
      clock-show-seconds = true;
      document-font-name = "Atkinson Hyperlegible Next ${toString defaultFontSize}";
      font-hinting = "slight";
      font-name = "Atkinson Hyperlegible Next ${toString defaultFontSize}";
      monospace-font-name = "Berkeley Maple NF Regular ${toString defaultFontSize}";
    };

    # Window Manager Preferences
    "org/gnome/desktop/wm/preferences" = {
      titlebar-font = "Atkinson Hyperlegible Next Medium, ${toString defaultFontSize}";
      num-workspaces = lib.gvariant.mkInt32 numWorkspaces;
      resize-with-right-button = true;
      audible-bell = false;
    };

    # Mutter Configuration (compositor)
    "org/gnome/mutter" = {
      dynamic-workspaces = false;
      workspace-only-on-primary = true;
      experimental-features = [
        "scale-monitor-framebuffer"
        "variable-refresh-rate"
        "xwayland-native-scaling"
      ];
    };
    # Shell Keybindings - Disable default app switcher keybindings (Super+1-9)
    "org/gnome/shell/keybindings" = lib.attrsets.genAttrs (lib.lists.map (
      n: "switch-to-application-${toString n}"
    ) (lib.lists.range 1 9)) (_: lib.gvariant.mkEmptyArray lib.gvariant.type.string);

    # Mutter Keybindings - Window tiling shortcuts
    "org/gnome/mutter/keybindings" = {
      move-to-center = [ "<Super>Return" ];
      toggle-tiled-left = [ "<Super>a" ];
      toggle-tiled-right = [ "<Super>d" ];
    };

    # Window Manager Keybindings
    "org/gnome/desktop/wm/keybindings" =
      let
        manualKeybindings = {
          maximize = [ "<Super><Shift>Return" ];
          move-to-side-n = [ "<Super>w" ];
          move-to-side-s = [ "<Super>s" ];
          toggle-fullscreen = [ "<Alt>F11" ];
          toggle-maximized = [ "<Alt>F10" ];
        };
        # Generate Super+1-6 for workspace switching
        switchKeybindings = generateKeybindings "switch-to-workspace" "<Super>" [ ] numWorkspaces;
        # Generate Super+Shift+1-6 for moving windows to workspaces
        moveKeybindings = generateKeybindings "move-to-workspace" "<Super>" [ "<Shift>" ] numWorkspaces;
      in
      manualKeybindings // switchKeybindings // moveKeybindings;
    # GNOME Shell Extensions
    "org/gnome/shell" = {
      enabled-extensions = [
        "appindicatorsupport@rgcjonas.gmail.com"
        "arcmenu@arcmenu.com"
        "auto-move-windows@gnome-shell-extensions.gcampax.github.com"
        "clipboard-indicator@tudmotu.com"
        "dash-to-dock@micxgx.gmail.com"
        "dash-to-panel@jderose9.github.com"
        "gsconnect@andyholmes.github.io"
        "kimpanel@kde.org"
        "pop-shell@system76.com"
        "system-monitor@gnome-shell-extensions.gcampax.github.com"
        "user-theme@gnome-shell-extensions.gcampax.github.com"
      ];
    };
  };
  ini = pkgs.writeText "desktop-settings.ini" (lib.generators.toDconfINI settings);
  keys = pkgs.writeText "desktop-dconf-keys" (
    lib.strings.concatLines (
      lib.lists.sort builtins.lessThan (
        lib.lists.flatten (
          lib.attrsets.mapAttrsToList (
            group: entries: map (key: "/${group}/${key}") (builtins.attrNames entries)
          ) settings
        )
      )
    )
  );
  apply = pkgs.writeShellScript "apply-desktop-settings" ''
    set -eu
    export LC_ALL=C
    state=${lib.strings.escapeShellArg "${config.xdg.state.directory}/euvlok"}
    ${pkgs.coreutils}/bin/mkdir -p "$state"
    if [ -f "$state/dconf-keys" ]; then
      ${pkgs.coreutils}/bin/comm -23 "$state/dconf-keys" ${keys} |
        while IFS= read -r key; do
          ${pkgs.dconf}/bin/dconf reset "$key"
        done
    fi
    ${pkgs.dconf}/bin/dconf load / < ${ini}
    ${pkgs.coreutils}/bin/install -m 0600 ${keys} "$state/dconf-keys"
  '';
in
{
  euvlok.home.activation = lib.modules.mkIf pkgs.stdenvNoCC.hostPlatform.isLinux ''
    if [ -n "''${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
      ${apply}
    elif [ -S "/run/user/$(id -u)/bus" ]; then
      DBUS_SESSION_BUS_ADDRESS="unix:path=/run/user/$(id -u)/bus" ${apply}
    else
      ${pkgs.dbus}/bin/dbus-run-session --dbus-daemon=${pkgs.dbus}/bin/dbus-daemon -- ${apply}
    fi
  '';
}
