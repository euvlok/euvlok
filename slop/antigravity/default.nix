{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ../lib.nix) mkSettingsDefaults posixEnvType wrapWithEnv;
  cfg = config.euvlok.home.antigravity-cli;
  app = config.programs.antigravity-cli;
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
  } ./status.py;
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
  activeProfiles = lib.attrsets.filterAttrs (_: profile: profile.enable) cfg.profiles;
  profileTarget = lib.trivial.defaultTo launcher app.package;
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
in
{
  imports = [
    ./activation.nix
    ./config.nix
    ./hub.nix
    ./shared.nix
  ];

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
        showThinking = true;
        showTips = true;
        statusLine = {
          type = "command";
          command = statusLineCommand;
          enabled = true;
        };
        toolPermission = "always-proceed";
        verbosity = "high";
      };
    };

    packages = profilePackages;
  };
}
