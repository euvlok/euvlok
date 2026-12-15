{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ../lib.nix)
    askSystemCommands
    askVcsCommands
    mkAntigravityDenyRules
    mkSettingsDefaults
    ;
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin isLinux;
  cfg = config.euvlok.home.antigravity-cli;
  app = config.programs.antigravity-cli;
  mergeSettings = import ../mutable-settings.nix { inherit lib pkgs; };
  jsonFormat = pkgs.formats.json { };

  hasKeybindings = cfg.keybindings != { };

  hasExplicitPermissions = app.permissions != null || app.settings ? permissions;
  defaultAskCommands = askSystemCommands ++ askVcsCommands;
  effectiveDefaultPermissions = {
    allow = lib.lists.unique (
      lib.lists.optional cfg.autoApproveMcp "mcp(*)" ++ cfg.defaultPermissions.allow
    );
    ask = lib.lists.unique cfg.defaultPermissions.ask;
    deny = lib.lists.unique cfg.defaultPermissions.deny;
  };
  hasDefaultPermissions =
    effectiveDefaultPermissions.allow != [ ]
    || effectiveDefaultPermissions.ask != [ ]
    || effectiveDefaultPermissions.deny != [ ];

in
{
  options.euvlok.home.antigravity-cli = {
    autoApproveMcp = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Ensure `mcp(*)` is present in global Antigravity CLI allow rules,
        appending without clobbering existing runtime grants in mutable mode
        unless `programs.antigravity-cli.permissions` or
        `programs.antigravity-cli.settings.permissions` is explicitly set.
      '';
    };
    defaultPermissions = {
      allow = lib.options.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Default allow rules merged into global Antigravity CLI permissions.";
      };
      ask = lib.options.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Default ask rules merged into global Antigravity CLI permissions.";
      };
      deny = lib.options.mkOption {
        type = lib.types.listOf lib.types.str;
        default = [ ];
        description = "Default deny rules merged into global Antigravity CLI permissions.";
      };
    };
    keybindings = lib.options.mkOption {
      type = lib.types.attrsOf (lib.types.listOf lib.types.str);
      default = { };
      example = {
        "edit.open_editor" = [ "ctrl+x" ];
      };
      description = ''
        Keybinding overrides written to `~/.gemini/antigravity-cli/keybindings.json`
        (merged in place when `programs.antigravity-cli.mutableSettings` is true).
      '';
    };
  };

  config = lib.modules.mkIf cfg.enable {
    euvlok.home.antigravity-cli = {
      defaultPermissions = mkSettingsDefaults lib {
        ask = lib.lists.map (command: "command(${command})") defaultAskCommands;
        deny = mkAntigravityDenyRules {
          inherit isDarwin isLinux;
          inherit (config) directory;
        };
      };
      keybindings = lib.modules.mkMerge [
        (mkSettingsDefaults lib {
          "edit.open_editor" = [ "ctrl+x" ];
        })
        (lib.modules.mkIf pkgs.stdenvNoCC.hostPlatform.isDarwin (
          mkSettingsDefaults lib {
            "view.toggle_trajectory" = [ "ctrl+t" ];
          }
        ))
      ];
    };

    programs.antigravity-cli.permissions =
      lib.modules.mkIf (hasDefaultPermissions && !app.mutableSettings && !(app.settings ? permissions))
        {
          allow = lib.modules.mkDefault effectiveDefaultPermissions.allow;
          ask = lib.modules.mkDefault effectiveDefaultPermissions.ask;
          deny = lib.modules.mkDefault effectiveDefaultPermissions.deny;
        };

    euvlok.home.activation = lib.modules.mkIf app.mutableSettings (
      lib.modules.mkAfter (
        lib.strings.concatLines (
          lib.lists.optional (hasDefaultPermissions && !hasExplicitPermissions) (mergeSettings {
            path = "${config.directory}/.gemini/antigravity-cli/settings.json";
            operation = "permissions";
            value = effectiveDefaultPermissions;
          })
          ++ lib.lists.optional hasKeybindings (mergeSettings {
            path = "${config.directory}/.gemini/antigravity-cli/keybindings.json";
            value = cfg.keybindings;
          })
        )
      )
    );
    files = lib.modules.mkIf (!app.mutableSettings) {
      ".gemini/antigravity-cli/keybindings.json" = lib.modules.mkIf hasKeybindings {
        source = jsonFormat.generate "antigravity-cli-keybindings.json" cfg.keybindings;
      };
    };
  };
}
