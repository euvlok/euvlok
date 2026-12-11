{ lib, ... }:
let
  aliases = lib.mkOption {
    type = lib.types.attrsOf lib.types.str;
    default = { };
  };
in
{
  options.euvlok.home.shell = {
    inherit aliases;
    bourneAliases = aliases;
  };
}
