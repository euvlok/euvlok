{
  configDir,
  lib,
  package,
  pkgs,
}:
let
  writePython315 = import ../lib/python.nix;
  launcherScript = writePython315 pkgs "codex-launcher.py" {
    flakeIgnore = [
      "E501"
      "W503"
    ];
  } (builtins.readFile ./launcher.py);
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
  inherit (package) version;
  paths = [ package ];
  postBuild = ''
    # Replace only the original executable in the joined tree
    ln -sfn ${lib.meta.getExe launcherExecutable} "$out/bin/codex"
  '';
  meta = package.meta // {
    mainProgram = "codex";
  };
}
