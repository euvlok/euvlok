{ pkgs, ... }:
let
  inherit (pkgs) bulwark-plugins;

  plugins = [
    {
      package = bulwark-plugins.pgp-true-end-to-end;
      config.allowPersistentKeys = true;
    }
    {
      package = bulwark-plugins.smime;
    }
    {
      package = bulwark-plugins.external-link-warning;
      forceEnabled = true;
      config.trustedDomains = "tenjin-dk.com, tenjin.com, meanrin.cat";
    }
    {
      package = bulwark-plugins.external-mail-warning;
      forceEnabled = true;
      config.safeDomains = "tenjin-dk.com, tenjin.com, meanrin.cat";
    }
    {
      package = bulwark-plugins.spam-score;
      forceEnabled = true;
    }
    {
      package = bulwark-plugins.impersonation-notice;
      forceEnabled = true;
      config = {
        returnUrl = "https://stalwart.tenjin.com/admin";
        returnLabel = "Back to Stalwart Admin";
      };
    }
    {
      package = bulwark-plugins.calendar-agenda;
    }
    {
      package = bulwark-plugins.quick-notes;
    }
  ];
in
{
  # Use the build-time plugin registry until Nixpkgs includes PR #561326
  disabledModules = [ "services/web-apps/bulwark.nix" ];
  imports = [
    (builtins.fetchurl {
      url = "https://raw.githubusercontent.com/NixOS/nixpkgs/be8f5e75645bf3520e9992fa8c797a8aba44980f/nixos/modules/services/web-apps/bulwark.nix";
      sha256 = "sha256-7oIXkBY1Z/WSS38GZoaM/A0FX/5YXD8lsGDiV5hQKLs=";
    })
  ];

  services.bulwark = {
    enable = true;
    # Stalwart 1.x needs Bulwark >= 1.18 (Nixpkgs has 1.14.2)
    package = pkgs.callPackage ./package.nix { };
    hostname = "127.0.0.1";
    port = 3000;
    updateCheck.enabled = false;
    inherit plugins;
    settings = {
      jmapServerUrl = "https://mail.tenjin-dk.com";
      stalwartFeaturesEnabled = true;
      stalwartAdminAccess = "auto";
      branding.appName = "Tenjin Mail";
    };
    policies = {
      approvedPlugins = map (plugin: plugin.package.pluginName) plugins;
      features = {
        pluginsEnabled = true;
        requirePluginApproval = true;
        smimeEnabled = true;
        contactsEnabled = true;
        calendarTasksEnabled = true;
        customKeywordsEnabled = true;
        templatesEnabled = true;
        folderIconsEnabled = true;
        hoverActionsConfigEnabled = true;
        externalContentEnabled = true;
        crossUnreadViewEnabled = true;
        crossStarredViewEnabled = true;
        crossAllViewEnabled = true;
        unifiedCrossAccountEnabled = true;
        filesEnabled = false;
        debugModeEnabled = false;
      };
      restrictions.debugMode = {
        hidden = true;
        locked = true;
      };
      themePolicy.defaultThemeId = "builtin-catppuccin";
    };
  };

  systemd.services.bulwark = {
    after = [ "stalwart.service" ];
    environment.PLUGIN_SECRETS_DIR = "/var/lib/bulwark/plugin-secrets";
  };
}
