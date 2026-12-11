{
  pkgs,
  lib,
  config,
  ...
}:
let
  codexLib = import ./lib.nix;
  inherit (import ../lib.nix) mkSettingsDefaults;
  codexSettings = import ./settings.nix;
  cfg = config.euvlok.home.codex;
  inherit (codexLib { inherit config lib pkgs; }) configDir environment;
  launcher = import ./launcher.nix {
    inherit configDir lib pkgs;
    inherit (cfg) package;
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
    ./profiles.nix
    ./writable.nix
    ./desktop.nix
    ../omp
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
    packages = lib.lists.optional cfg.opencode.enable pkgs.unstable.opencode;
    environment.sessionVariables = environment;
    euvlok.home.shell.aliases.cx = "codex";

    programs.codex = {
      enable = true;
      package = lib.modules.mkDefault launcher;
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
