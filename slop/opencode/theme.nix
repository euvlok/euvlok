{
  config,
  lib,
  options,
  ...
}:
let
  cfg = config.catppuccin.opencode;
  theme =
    if
      lib.elem cfg.flavor [
        "frappe"
        "macchiato"
      ]
    then
      "catppuccin-${cfg.flavor}"
    else
      "catppuccin";
  v2 = lib.versionAtLeast (lib.getVersion config.programs.opencode.package) "2.0.0";
in
{
  options.catppuccin.opencode = {
    enable = lib.mkEnableOption "Catppuccin for OpenCode" // {
      default = config.catppuccin.autoEnable;
    };
    flavor = lib.mkOption {
      inherit (options.catppuccin.flavor) type;
      default = config.catppuccin.flavor;
    };
  };

  config = lib.optionalAttrs (options ? programs.opencode.cli) (
    lib.mkIf (config.catppuccin.enable && cfg.enable && config.programs.opencode.enable) {
      programs.opencode.cli.theme.name = lib.mkIf v2 theme;
      programs.opencode.tui.theme = lib.mkIf (!v2) theme;
    }
  );
}
