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
    enable = lib.mkEnableOption "btop";
    settings = lib.mkOption {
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
  config = lib.mkIf cfg.enable {
    packages = [ pkgs.btop ];
    xdg.config.files."btop/btop.conf" = lib.mkIf (cfg.settings != { }) {
      text = lib.generators.toKeyValue { mkKeyValue = k: v: "${k} = ${builtins.toJSON v}"; } cfg.settings;
    };
  };
}
