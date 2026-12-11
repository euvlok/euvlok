{
  configDir,
  lib,
  package,
  pkgs,
}:
let
  inherit (import ../lib.nix) writePython315;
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
      CODEX_REAL_BIN = lib.meta.getExe package;
      CODEX_HOME = configDir;
    };
    text = ''
      exec ${launcherScript} "$@"
    '';
  };
in
pkgs.symlinkJoin {
  name = "codex-euvlok";
  version = lib.strings.getVersion package;
  paths = [ package ];
  postBuild = ''
    # Replace only the original executable in the joined tree
    ln -sfn ${lib.meta.getExe launcherExecutable} "$out/bin/codex"
  '';
  meta = package.meta // {
    mainProgram = "codex";
  };
}
