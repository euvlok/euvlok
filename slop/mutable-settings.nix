{ lib, pkgs }:
{
  path,
  value,
  format ? "json",
  operation ? "merge",
}:
let
  python = pkgs.python3.withPackages (
    p:
    lib.optional (format == "json5") p.json5
    ++ lib.optional (format == "toml") p.tomli-w
    ++ lib.optional (format == "yaml") p.pyyaml
  );
  source = (pkgs.formats.json { }).generate "managed-settings.json" value;
in
lib.escapeShellArgs [
  "${python}/bin/python3"
  "${./mutable-settings.py}"
  format
  operation
  path
  source
  builtins.storeDir
]
