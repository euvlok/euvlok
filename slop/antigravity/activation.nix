{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ../lib.nix) askSystemCommands askVcsCommands mkSettingsDefaults;
  cfg = config.euvlok.home.antigravity-cli;
  app = config.programs.antigravity-cli;
  mergeSettings = import ../mutable-settings.nix { inherit lib pkgs; };
  jsonFormat = pkgs.formats.json { };

  # Register the managed skills directory without replacing other collections
  hasManagedSkills = app.skills != { } || app.commands != { };
  skillsEntryPath = "~/.gemini/antigravity-cli/skills";
  skillsManifest = {
    entries = [ { path = skillsEntryPath; } ];
  };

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
        deny = [
          "read_file(.env)"
          "read_file(${config.directory}/.ssh)"
        ];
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
      lib.modules.mkIf
        (hasDefaultPermissions && !app.mutableSettings && !(app.settings ? permissions))
        {
          allow = lib.modules.mkDefault effectiveDefaultPermissions.allow;
          ask = lib.modules.mkDefault effectiveDefaultPermissions.ask;
          deny = lib.modules.mkDefault effectiveDefaultPermissions.deny;
        };

    euvlok.home.activation = lib.mkIf app.mutableSettings (
      lib.mkAfter (
        lib.concatLines (
          lib.optional hasManagedSkills (mergeSettings {
            path = "${config.directory}/.gemini/config/skills.json";
            operation = "skills";
            value = skillsManifest;
          })
          ++ lib.optional (hasDefaultPermissions && !hasExplicitPermissions) (mergeSettings {
            path = "${config.directory}/.gemini/antigravity-cli/settings.json";
            operation = "permissions";
            value = effectiveDefaultPermissions;
          })
          ++ lib.optional hasKeybindings (mergeSettings {
            path = "${config.directory}/.gemini/antigravity-cli/keybindings.json";
            value = cfg.keybindings;
          })
        )
      )
    );
    files = lib.mkIf (!app.mutableSettings) {
      ".gemini/config/skills.json" = lib.mkIf hasManagedSkills {
        source = jsonFormat.generate "antigravity-cli-skills.json" skillsManifest;
      };
      ".gemini/antigravity-cli/keybindings.json" = lib.mkIf hasKeybindings {
        source = jsonFormat.generate "antigravity-cli-keybindings.json" cfg.keybindings;
      };
    };
  };
}
