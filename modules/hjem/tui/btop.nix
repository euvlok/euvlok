{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.btop;
in
{
  options.programs.btop = {
    enable = lib.options.mkEnableOption "btop";
    settings = lib.options.mkOption {
      type = lib.types.attrsOf (
        lib.types.oneOf [
          lib.types.str
          lib.types.bool
          lib.types.int
        ]
      );
      default = { };
    };
  };
  config = lib.modules.mkIf cfg.enable {
    packages = [ pkgs.btop ];
    xdg.config.files."btop/btop.conf" = lib.modules.mkIf (cfg.settings != { }) {
      generator = lib.generators.toKeyValue {
        mkKeyValue = lib.generators.mkKeyValueDefault { mkValueString = lib.strings.toJSON; } " = ";
      };
      value = cfg.settings;
    };
  };
}
