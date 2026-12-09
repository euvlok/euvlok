{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ../lib.nix) mkSettingsDefaults writePython315;
  inherit (import ./lib.nix) codexLib codexSettings;

  cfg = config.euvlok.home.codex;
  inherit (codexLib { inherit config lib pkgs; }) configDir environment;

  launcherScript = writePython315 pkgs "codex-launcher.py" {
    flakeIgnore = [
      "E501"
      "W503"
    ];
  } ./launcher.py;

  launcherExecutable = pkgs.writeShellApplication {
    name = "codex";
    meta.mainProgram = "codex";
    runtimeEnv = {
      CODEX_REAL_BIN = lib.meta.getExe cfg.package;
      CODEX_HOME = configDir;
    };
    text = ''
      exec ${launcherScript} "$@"
    '';
  };

  launcher = pkgs.symlinkJoin {
    name = "codex-euvlok";
    version = lib.strings.getVersion cfg.package;
    paths = [ cfg.package ];
    postBuild = ''
      # Replace only the original executable in the joined tree
      ln -sfn ${lib.meta.getExe launcherExecutable} "$out/bin/codex"
    '';
    meta = cfg.package.meta // {
      mainProgram = "codex";
    };
  };

  notify = pkgs.writeShellApplication {
    name = "codex-notify";
    meta.mainProgram = "codex-notify";
    bashOptions = [ ];
    text = ''
      client=${lib.strings.escapeShellArg "${configDir}/computer-use/Codex Computer Use.app/Contents/SharedSupport/SkyComputerUseClient.app/Contents/MacOS/SkyComputerUseClient"}
      if [[ -x "$client" ]]; then
        exec "$client" turn-ended "$@"
      fi
    '';
  };
in
{
  imports = [
    ./config.nix
    ./desktop.nix
    ./omp.nix
  ];

  options.euvlok.home.codex = {
    enable = lib.options.mkEnableOption "Codex";
    package = lib.options.mkPackageOption pkgs "codex" {
      default = [ "codex" ];
      extraDescription = "The native CLI is used by the terminal and desktop app";
    };
    opencode.enable = lib.options.mkEnableOption "OpenCode alongside Codex";
  };

  config = lib.modules.mkIf cfg.enable {
    home.packages = lib.lists.optional cfg.opencode.enable pkgs.unstable.opencode;
    home.sessionVariables = environment;
    home.shellAliases.cx = "codex";

    programs.codex = {
      enable = true;
      package = lib.modules.mkDefault launcher;
      # Home Manager's merger resolves XDG config paths under the home
      # directory, so retain writable copies for an external XDG root
      mutableSettings = lib.modules.mkDefault (
        !config.home.preferXdgDirectories
        || lib.strings.hasPrefix "${config.home.homeDirectory}/" config.xdg.configHome
      );
      settings = lib.modules.mkMerge [
        (mkSettingsDefaults lib codexSettings)
        (lib.modules.mkIf pkgs.stdenvNoCC.hostPlatform.isDarwin (
          mkSettingsDefaults lib {
            tui.keymap.global.open_transcript = "ctrl-t";
            notify = [ (lib.meta.getExe notify) ];
          }
        ))
      ];
    };
  };
}
