{
  config,
  lib,
  osConfig ? null,
  pkgs,
  ...
}:
let
  inherit (import ../lib.nix)
    askSystemCommands
    askVcsCommands
    mkAntigravityDenyRules
    mkSettingsDefaults
    posixEnvType
    ;
  cfg = config.euvlok.home.antigravity-hub;
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin isLinux;
  isNvidia = isLinux && (osConfig.euvlok.nixos.nvidia.enable or false);
  defaultAskRules = lib.lists.map (command: "command(${command})") (
    askSystemCommands ++ askVcsCommands
  );
  defaultDenyRules = mkAntigravityDenyRules {
    inherit isDarwin isLinux;
    inherit (config) directory;
  };

  mainProgram = cfg.package.meta.mainProgram or "antigravity";
  environment = lib.attrsets.filterAttrs (_: value: value != null) cfg.environment;

  defaultEnableFeatures = [
    "ForceEnableWebGpuInterop"
    "ReduceOpsTaskSplitting"
    "TouchpadOverscrollHistoryNavigation"
  ]
  ++ lib.lists.optionals isLinux [
    "WaylandWindowDecorations"
    "WaylandPerSurfaceScale"
    "WaylandLinuxDrmSyncobj"
    "AcceleratedVideoDecodeLinuxGL"
    "AcceleratedVideoDecodeLinuxZeroCopyGL"
  ]
  ++ lib.lists.optionals isNvidia [
    "VaapiOnNvidiaGPUs"
    "VaapiIgnoreDriverChecks"
  ];

  enableFeatures = lib.lists.unique (defaultEnableFeatures ++ cfg.enableFeatures);
  disableFeatures = lib.lists.unique cfg.disableFeatures;

  commandLineArgs =
    lib.cli.toCommandLineGNU { } {
      enable-logging = "stderr";
      enable-features =
        if enableFeatures == [ ] then null else lib.strings.concatStringsSep "," enableFeatures;
      disable-features =
        if disableFeatures == [ ] then null else lib.strings.concatStringsSep "," disableFeatures;
      ozone-platform = if isLinux then "wayland" else null;
      enable-wayland-ime = isLinux;
      wayland-text-input-version = if isLinux then 3 else null;
      ignore-gpu-blocklist = isLinux;
      enable-gpu-rasterization = isLinux;
      enable-zero-copy = isLinux;
      log-gpu-control-list-decisions = cfg.gpuLogging;
      remote-debugging-port = cfg.remoteDebuggingPort;
      remote-debugging-address = if cfg.remoteDebuggingPort != null then "127.0.0.1" else null;
    }
    ++ cfg.extraArgs;

  wrapperArgs =
    # Unset NIXOS_OZONE_WL on Linux so the upstream eupkgs wrapper does not
    # prepend its own --ozone-platform-hint and --enable-features flags
    lib.lists.optionals isLinux [
      "--unset"
      "NIXOS_OZONE_WL"
    ]
    ++ lib.lists.concatLists (
      lib.attrsets.mapAttrsToList (name: value: [
        "--set"
        name
        value
      ]) environment
    )
    ++ lib.lists.concatMap (flag: [
      "--add-flag"
      flag
    ]) commandLineArgs;

  wrappedPackage = pkgs.symlinkJoin {
    name = "${cfg.package.pname or "antigravity-hub"}-wrapped";
    version = cfg.package.version or "";
    paths = [ cfg.package ];
    nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
    postBuild = lib.strings.optionalString (wrapperArgs != [ ]) ''
      wrapProgram "$out/bin/"${lib.strings.escapeShellArg mainProgram} ${lib.strings.escapeShellArgs wrapperArgs}
    '';
    meta = (cfg.package.meta or { }) // {
      inherit mainProgram;
    };
  };
in
{
  options.euvlok.home.antigravity-hub = {
    enable = lib.options.mkEnableOption "Antigravity Hub";

    package = lib.options.mkPackageOption pkgs "antigravity-hub" {
      default = [
        "eupkgs"
        "antigravity-hub"
      ];
    };

    enableFeatures = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Extra Chromium/Electron feature names appended to `--enable-features`.";
    };

    disableFeatures = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Chromium/Electron feature names passed via `--disable-features`.";
    };

    remoteDebuggingPort = lib.options.mkOption {
      type = lib.types.nullOr lib.types.port;
      default = null;
      example = 9222;
      description = ''
        Localhost-only Chrome DevTools Protocol port passed via
        `--remote-debugging-port` for inspecting GPU and renderer state.
      '';
    };

    gpuLogging = lib.options.mkEnableOption "GPU control-list decision logging";

    extraArgs = lib.options.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "Additional command-line flags appended to the Antigravity Hub launcher.";
    };

    environment = lib.options.mkOption {
      type = posixEnvType lib;
      default = { };
      description = ''
        Environment variables exported by the Antigravity Hub launcher. Names
        must be valid shell identifiers; null omits a default without removing
        an inherited value.
      '';
    };
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion = isLinux || isDarwin;
        message = "euvlok.home.antigravity-hub is only available on Linux and macOS";
      }
    ];

    programs.antigravity = {
      enable = true;
      config.userSettings = mkSettingsDefaults lib {
        autoExecutionPolicy = "CASCADE_COMMANDS_AUTO_EXECUTION_EAGER";
        enableTerminalSandbox = false;
        globalPermissionGrants = {
          ask = defaultAskRules;
          deny = defaultDenyRules;
        };
        permissionPreset = "AGENT_PERMISSION_PRESET_TURBO";
        verboseConversationSteps = true;
      };
    };
    packages = [ wrappedPackage ];
  };
}
