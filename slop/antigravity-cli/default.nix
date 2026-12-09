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
    mkSettingsDefaults
    posixEnvType
    wrapWithEnv
    ;

  cfg = config.euvlok.home.antigravity-cli;
  hmCfg = config.programs.antigravity-cli;
  jsonFormat = pkgs.formats.json { };
  environment = lib.attrsets.filterAttrs (_: value: value != null) cfg.environment;
  mainProgram = cfg.package.meta.mainProgram or "agy";

  launcher = wrapWithEnv {
    inherit lib pkgs environment;
    inherit (cfg) package;
    name = "antigravity-cli-euvlok";
    program = mainProgram;
  };

  statusLineScript = pkgs.writers.writePython3 "antigravity-statusline.py" {
    libraries = [ pkgs.python3Packages.rich ];
  } ./statusline.py;

  statusLineCommand =
    if cfg.statusLine.palette == null then
      "${statusLineScript}"
    else
      lib.meta.getExe (
        pkgs.writeShellApplication {
          name = "antigravity-statusline";
          meta.mainProgram = "antigravity-statusline";
          text = ''
            exec ${statusLineScript} --palette ${jsonFormat.generate "antigravity-statusline-palette.json" cfg.statusLine.palette} "$@"
          '';
        }
      );

  # Home Manager installs skills and migrated commands under
  # ~/.gemini/antigravity-cli/skills, while Antigravity CLI discovers global
  # skills from ~/.gemini/config/skills and ~/.gemini/config/skills.json
  hasManagedSkills = hmCfg.skills != { } || hmCfg.commands != { };
  skillsEntryPath = "~/.gemini/antigravity-cli/skills";
  skillsManifest = jsonFormat.generate "antigravity-cli-skills.json" {
    entries = [ { path = skillsEntryPath; } ];
  };

  hasKeybindings = cfg.keybindings != { };
  keybindingsFile = jsonFormat.generate "antigravity-cli-keybindings.json" cfg.keybindings;

  hasExplicitPermissions = hmCfg.permissions != null || hmCfg.settings ? permissions;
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
  defaultPermissionsManifest = jsonFormat.generate "antigravity-cli-default-permissions.json" effectiveDefaultPermissions;

  activeProfiles = lib.attrsets.filterAttrs (_: profile: profile.enable) cfg.profiles;
  profileTarget = lib.trivial.defaultTo launcher hmCfg.package;
  profilePackages = lib.attrsets.mapAttrsToList (
    name: profile:
    let
      settingsFile = jsonFormat.generate "antigravity-cli-${name}-settings.json" profile.settings;
      extraArgs =
        profile.args
        ++ lib.lists.optionals (profile.settings != { }) [
          "--settings"
          "${settingsFile}"
        ];
    in
    pkgs.writeShellApplication {
      name = "${mainProgram}-${name}";
      meta.mainProgram = "${mainProgram}-${name}";
      text = ''
        exec ${lib.meta.getExe profileTarget} ${lib.strings.escapeShellArgs extraArgs} "$@"
      '';
    }
  ) activeProfiles;

  /**
    Merge a static JSON fragment into a writable Antigravity CLI config file

    # Inputs

    `args` (attribute set)
    : `path` (required)
      : Destination JSON file path

      `staticSettings` (required)
      : Derivation or path containing the static JSON input

      `jqOperation` (required)
      : jq expression merging `$dynamic` and `$static`

    # Type
    ```
    mkJsonMerger :: AttrSet -> String
    ```

    # Examples
    :::{.example}
    ## `mkJsonMerger` usage example
    ```nix
    mkJsonMerger {
      path = "/home/me/.gemini/antigravity-cli/keybindings.json";
      staticSettings = keybindingsFile;
      jqOperation = "$dynamic * $static";
    }
    => activation script merging keybindingsFile into keybindings.json
    ```
    :::
  */
  mkJsonMerger =
    {
      path,
      staticSettings,
      jqOperation,
    }:
    lib.hm.generators.mkImpureConfigMerger {
      inherit
        pkgs
        path
        staticSettings
        jqOperation
        ;
      format = "json";
      empty = "{}";
      mode = "600";
    };
in
{
  options.euvlok.home.antigravity-cli = {
    enable = lib.options.mkEnableOption "Antigravity CLI";
    package = lib.options.mkPackageOption pkgs "antigravity-cli" {
      default = [
        "eupkgs"
        "antigravity-cli"
      ];
    };
    environment = lib.options.mkOption {
      type = posixEnvType lib;
      default = { };
      example = {
        AGY_CLI_HIDE_LOGO = "1";
        ANTIGRAVITY_SENTRY_SAMPLE_RATE = null;
      };
      description = ''
        Environment variables exported by the Antigravity CLI launcher.
        Names must be valid shell identifiers; null omits a default
        without removing an inherited value. Set credentials in the
        launching environment instead, since these values are public in
        the Nix store.
      '';
    };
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
    statusLine.palette = lib.options.mkOption {
      type = lib.types.nullOr (lib.types.attrsOf lib.types.str);
      default = null;
      example = {
        accent = "#f2cdcd";
        effort = "#cba6f7";
        project = "#89b4fa";
        branch = "#94e2d5";
        cost = "#cba6f7";
        ok = "#a6e3a1";
        warn = "#f9e2af";
        crit = "#f38ba8";
        mode = "#74c7ec";
        dim = "#a6adc8";
        separator = "#6c7086";
      };
      description = ''
        Optional truecolor hex palette passed to the Antigravity CLI statusline
        script via `--palette`. Leave null to inherit the terminal's 16-color
        ANSI palette.
      '';
    };
    profiles = lib.options.mkOption {
      type = lib.types.addCheck (lib.types.attrsOf (
        lib.types.submodule {
          options = {
            enable = lib.options.mkOption {
              type = lib.types.bool;
              default = true;
              description = "Whether to install the wrapper executable for this profile.";
            };
            args = lib.options.mkOption {
              type = lib.types.listOf lib.types.str;
              default = [ ];
              description = "Extra CLI flags passed to the wrapped Antigravity CLI launcher.";
            };
            settings = lib.options.mkOption {
              inherit (jsonFormat) type;
              default = { };
              description = "Session-only settings JSON passed via `--settings`.";
            };
          };
        }
      )) (profiles: lib.lists.all lib.strings.isValidPosixName (lib.attrsets.attrNames profiles));
      default = { };
      description = ''
        Named Antigravity CLI profile wrappers installed as `agy-<name>`.
        Set `profiles.<name>.enable = false` to disable a default profile wrapper.
      '';
    };
  };

  config = lib.modules.mkIf cfg.enable {
    # Do not hardcode SSL_CERT_FILE here: Go treats it exclusively, which
    # would break TLS on hosts without tenjin-ca.nix (e.g. faputa)
    euvlok.home.antigravity-cli = {
      environment = mkSettingsDefaults lib {
        AGY_CLI_DISABLE_AUTO_UPDATE = "true";
        ANTIGRAVITY_DISABLE_EMBEDDED_RIPGREP = "true";
        ANTIGRAVITY_SENTRY_SAMPLE_RATE = "0";
        NODE_EXTRA_CA_CERTS = "/etc/ssl/certs/ca-certificates.crt";
      };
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
      profiles = mkSettingsDefaults lib {
        safe = {
          args = [ "--sandbox" ];
          settings = {
            agentMode = "";
            allowNonWorkspaceAccess = false;
            enableTerminalSandbox = true;
            toolPermission = "request-review";
            permissions.ask = [
              "mcp(*)"
              "read_url(*)"
              "execute_url(*)"
            ];
          };
        };
        review = {
          args = [
            "--mode"
            "plan"
            "--sandbox"
          ];
          settings = {
            agentMode = "plan";
            allowNonWorkspaceAccess = false;
            enableTerminalSandbox = true;
            toolPermission = "request-review";
            permissions.deny = [
              "write_file(*)"
              "mcp(*)"
              "execute_url(*)"
            ];
          };
        };
      };
    };

    programs.antigravity-cli = {
      enable = true;
      package = lib.modules.mkDefault launcher;
      mutableSettings = lib.modules.mkDefault true;
      settings = mkSettingsDefaults lib {
        agentMode = "accept-edits";
        allowNonWorkspaceAccess = false;
        clearScrollbackOnResize = false;
        enableTerminalSandbox = false;
        notifications = true;
        queuedMessages = "queue";
        showFeedbackSurvey = false;
        showTips = false;
        statusLine = {
          type = "command";
          command = statusLineCommand;
          enabled = true;
        };
        toolPermission = "always-proceed";
      };
      permissions =
        lib.modules.mkIf
          (hasDefaultPermissions && !hmCfg.mutableSettings && !(hmCfg.settings ? permissions))
          {
            allow = lib.modules.mkDefault effectiveDefaultPermissions.allow;
            ask = lib.modules.mkDefault effectiveDefaultPermissions.ask;
            deny = lib.modules.mkDefault effectiveDefaultPermissions.deny;
          };
    };

    home = {
      packages = profilePackages;
      activation = {
        antigravitySkillsManifest = lib.modules.mkIf (hasManagedSkills && hmCfg.mutableSettings) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] (mkJsonMerger {
            path = "${config.home.homeDirectory}/.gemini/config/skills.json";
            staticSettings = skillsManifest;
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
          })
        );
        antigravityDefaultPermissions =
          lib.modules.mkIf (hasDefaultPermissions && hmCfg.mutableSettings && !hasExplicitPermissions)
            (
              lib.hm.dag.entryAfter
                [
                  "linkGeneration"
                  "antigravitySettings"
                ]
                (mkJsonMerger {
                  path = "${config.home.homeDirectory}/.gemini/antigravity-cli/settings.json";
                  staticSettings = defaultPermissionsManifest;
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
                })
            );
        antigravityKeybindings = lib.modules.mkIf (hasKeybindings && hmCfg.mutableSettings) (
          lib.hm.dag.entryAfter [ "linkGeneration" ] (mkJsonMerger {
            path = "${config.home.homeDirectory}/.gemini/antigravity-cli/keybindings.json";
            staticSettings = keybindingsFile;
            jqOperation = ''
              if ($dynamic | type) == "object" then
                $dynamic * $static
              else
                error("expected JSON object in keybindings.json")
              end
            '';
          })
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
