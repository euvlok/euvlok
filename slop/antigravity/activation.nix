{
  config,
  lib,
  pkgs,
  ...
}:
let
  mkSettingsDefaults = import ../lib/defaults.nix;
  cfg = config.euvlok.home.antigravity-cli;
  hmCfg = config.programs.antigravity-cli;
  jsonFormat = pkgs.formats.json { };
  # Home Manager installs skills and migrated commands under
  # ~/.gemini/antigravity-cli/skills, while Antigravity CLI discovers
  # global skills from ~/.gemini/config/skills and ~/.gemini/config/skills.json
  hasManagedSkills = hmCfg.skills != { } || hmCfg.commands != { };
  skillsEntryPath = "~/.gemini/antigravity-cli/skills";
  skillsManifest = jsonFormat.generate "antigravity-cli-skills.json" {
    entries = [ { path = skillsEntryPath; } ];
  };
  hasKeybindings = cfg.keybindings != { };
  keybindingsFile = jsonFormat.generate "antigravity-cli-keybindings.json" cfg.keybindings;
  hasExplicitPermissions = hmCfg.permissions != null || hmCfg.settings ? permissions;
  defaultAskCommands = [
    "sudo"
    "rm"
    "rmdir"
    "unlink"
    "git commit"
    "git push"
    "git send-pack"
    "git-push"
    "git-send-pack"
    "git lfs push"
    "jj git push"
    "jj gerrit upload"
    "git reset"
    "git restore"
    "git clean"
    "git checkout"
    "git switch"
    "git rebase"
    "git merge"
    "git cherry-pick"
    "git stash"
  ];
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
  defaultPermissionsManifest = jsonFormat.generate "antigravity-cli-default-permissions.json" effectiveDefaultPermissions;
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
          "read_file(${config.home.homeDirectory}/.ssh)"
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
      lib.modules.mkIf (hasDefaultPermissions && !hmCfg.mutableSettings)
        {
          allow = lib.modules.mkDefault effectiveDefaultPermissions.allow;
          ask = lib.modules.mkDefault effectiveDefaultPermissions.ask;
          deny = lib.modules.mkDefault effectiveDefaultPermissions.deny;
        };

    home = {
      activation = {
        antigravitySkillsManifest = lib.modules.mkIf (hasManagedSkills && hmCfg.mutableSettings) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] (
            lib.hm.generators.mkImpureConfigMerger {
              inherit pkgs;
              format = "json";
              empty = "{}";
              path = "${config.home.homeDirectory}/.gemini/config/skills.json";
              staticSettings = skillsManifest;
              mode = "600";
              jqOperation = ''
                if ($dynamic | type) == "object" then
                  $dynamic
                  | .entries = (
                      ((.entries // []) | map(select((.path // "") != ${lib.strings.toJSON skillsEntryPath})))
                      + $static.entries
                    )
                else
                  error("expected JSON object in skills.json")
                end
              '';
            }
          )
        );
        antigravityDefaultPermissions =
          lib.modules.mkIf (hasDefaultPermissions && hmCfg.mutableSettings && !hasExplicitPermissions)
            (
              lib.hm.dag.entryAfter
                [
                  "linkGeneration"
                  "antigravitySettings"
                ]
                (
                  lib.hm.generators.mkImpureConfigMerger {
                    inherit pkgs;
                    format = "json";
                    empty = "{}";
                    path = "${config.home.homeDirectory}/.gemini/antigravity-cli/settings.json";
                    staticSettings = defaultPermissionsManifest;
                    mode = "600";
                    jqOperation = ''
                      if ($dynamic | type) == "object" then
                        (($dynamic.permissions // {}) | if type == "object" then . else error("expected permissions object in settings.json") end) as $perms
                        | reduce ["allow", "ask", "deny"][] as $key ($perms;
                            if ($static[$key] | length) == 0 then .
                            else
                              ((.[$key] // []) | if type == "array" then . else error("expected permissions." + $key + " array in settings.json") end) as $existing
                              | ($static[$key] | map(select(. as $rule | all($existing[]; . != $rule)))) as $missing
                              | .[$key] = ($existing + $missing)
                            end
                          ) as $merged
                        | $dynamic | .permissions = $merged
                      else
                        error("expected JSON object in settings.json")
                      end
                    '';
                  }
                )
            );
        antigravityKeybindings = lib.modules.mkIf (hasKeybindings && hmCfg.mutableSettings) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] (
            lib.hm.generators.mkImpureConfigMerger {
              inherit pkgs;
              format = "json";
              empty = "{}";
              path = "${config.home.homeDirectory}/.gemini/antigravity-cli/keybindings.json";
              staticSettings = keybindingsFile;
              mode = "600";
              jqOperation = ''
                if ($dynamic | type) == "object" then
                  $dynamic * $static
                else
                  error("expected JSON object in keybindings.json")
                end
              '';
            }
          )
        );
      };
      file = {
        ".gemini/config/skills.json" = lib.modules.mkIf (hasManagedSkills && !hmCfg.mutableSettings) {
          source = skillsManifest;
        };
        ".gemini/antigravity-cli/keybindings.json" =
          lib.modules.mkIf (hasKeybindings && !hmCfg.mutableSettings)
            {
              source = keybindingsFile;
            };
      };
    };
  };
}
