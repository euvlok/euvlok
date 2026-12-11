{
  lib,
  config,
  pkgs,
  ...
}:
let
  cfg = config.euvlok.home.zellij;
in
{
  imports = [ ./settings.nix ];

  options.euvlok.home.zellij = {
    enable = lib.options.mkEnableOption "Zellij";

    autoStart = lib.options.mkEnableOption "Zellij on interactive shell startup" // {
      description = ''
        Whether to start Zellij automatically in Bash, Fish, and Zsh.
        The shells must be enabled separately. The shared nix-darwin Zsh
        module also supports this option for the primary user.

        Individual shells can be excluded with
        {option}`programs.zellij.enableBashIntegration`,
        {option}`programs.zellij.enableFishIntegration`, and
        {option}`programs.zellij.enableZshIntegration`.
      '';
    };
  };

  options.programs.zellij = {
    enable = lib.mkEnableOption "Zellij" // {
      default = cfg.enable;
    };
    settings = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.oneOf [
          lib.types.bool
          lib.types.int
          lib.types.str
        ]
      );
      default = { };
    };
  }
  // lib.genAttrs [ "enableBashIntegration" "enableFishIntegration" "enableZshIntegration" ] (
    _:
    lib.mkOption {
      type = lib.types.bool;
      default = cfg.autoStart;
    }
  );

  config = lib.mkIf config.programs.zellij.enable {
    packages = [ pkgs.zellij ];
    xdg.config.files."zellij/config.kdl" = {
      generator = lib.generators.toKeyValue {
        mkKeyValue = key: value: "${key} ${lib.strings.toJSON value}";
      };
      value = config.programs.zellij.settings;
    };
    environment.sessionVariables =
      lib.mkIf
        (
          config.programs.zellij.enableBashIntegration
          || config.programs.zellij.enableFishIntegration
          || config.programs.zellij.enableZshIntegration
        )
        {
          ZELLIJ_AUTO_ATTACH = lib.boolToString cfg.autoStart;
          ZELLIJ_AUTO_EXIT = "false";
        };
  };
}
