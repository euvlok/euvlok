{ lib, pkgs }:
{
  path,
  value,
  format ? "json",
  operation ? "merge",
}:
let
  library =
    {
      json5 = "json5";
      toml = "tomli-w";
      yaml = "pyyaml";
    }
    .${format} or null;
  python = if library == null then pkgs.python3 else pkgs.python3.withPackages (p: [ p.${library} ]);
  source = pkgs.writeText "managed-settings.json" (lib.strings.toJSON value);
in
lib.escapeShellArgs [
  python.interpreter
  "${./mutable-settings.py}"
  format
  operation
  path
  source
  builtins.storeDir
]
