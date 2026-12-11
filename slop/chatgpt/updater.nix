{
  lib,
  stdenvNoCC,
  nix-update-script,
  writeShellApplication,
  curl,
  python315,
}:

writeShellApplication {
  name = "chatgpt-update";
  meta.mainProgram = "chatgpt-update";
  runtimeInputs = [ curl ];
  text = ''
    export NIXPKGS_ALLOW_UNFREE=1
    version=$(${lib.meta.getExe python315} ${./update.py})
    exec ${
      lib.strings.escapeShellArgs (nix-update-script {
        attrPath = "chatgpt.unwrapped";
        extraArgs = [
          "--flake"
          "--format"
          "--override-filename=slop/chatgpt/rpm.nix"
          "--system=${stdenvNoCC.buildPlatform.system}"
          "--subpackage=updateSources.x86_64-linux"
          "--subpackage=updateSources.aarch64-linux"
        ];
      })
    } --version="$version" "$@"
  '';
}
