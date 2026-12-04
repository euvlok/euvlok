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
  environment = lib.attrsets.filterAttrs (_: value: value != null) cfg.environment;
  mainProgram = cfg.package.meta.mainProgram or "agy";
  launcher = pkgs.symlinkJoin {
    name = "antigravity-cli-euvlok";
    version = cfg.package.version or "";
    paths = [ cfg.package ];
    nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
    postBuild = lib.strings.optionalString (environment != { }) ''
      wrapProgram "$out/bin/"${lib.strings.escapeShellArg mainProgram} ${
        lib.strings.concatMapAttrsStringSep " " (
          name: value:
          lib.strings.escapeShellArgs [
            "--set"
            name
            value
          ]
        ) environment
      }
    '';
    inherit (cfg.package) meta;
  };
  statusLineScript = pkgs.writers.writePython3 "antigravity-statusline.py" {
    libraries = [ pkgs.python3Packages.rich ];
  } (builtins.readFile ./status.py);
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
in
{
  imports = [ ./activation.nix ];

  options.euvlok.home.antigravity-cli = {
    enable = lib.options.mkEnableOption "Antigravity CLI";
    package = lib.options.mkPackageOption pkgs "antigravity-cli" {
      default = [
        "unstable"
        "antigravity-cli"
      ];
    };
    environment = lib.options.mkOption {
      type = lib.types.addCheck (lib.types.attrsOf (lib.types.nullOr lib.types.str)) (
        variables:
        lib.lists.all (name: lib.strings.isValidPosixName name) (lib.attrsets.attrNames variables)
      );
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
        showTips = false;
        statusLine = {
          type = "command";
          command = "${statusLineScript}";
          enabled = true;
        };
        toolPermission = "always-proceed";
      };
    };

    home.packages = profilePackages;
  };
}
