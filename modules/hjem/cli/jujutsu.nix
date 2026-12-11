{
  pkgs,
  lib,
  config,
  ...
}:
{
  options.programs.jujutsu.settings = lib.mkOption {
    inherit (pkgs.formats.toml { }) type;
    default = { };
  };
  options.euvlok.home.jujutsu.enable = lib.options.mkEnableOption "Jujutsu";

  config = lib.modules.mkIf config.euvlok.home.jujutsu.enable {
    packages = [
      pkgs.jujutsu
      pkgs.watchman
    ];
    xdg.config.files."jj/config.toml".source =
      (pkgs.formats.toml { }).generate "jj-config.toml"
        config.programs.jujutsu.settings;
    programs.jujutsu = {
      settings = {
        core.fsmonitor = "watchman";
        core.watchman.register-snapshot-trigger = true;
        ui = {
          paginate = "auto";
          diff.format = "git";
        };
        git = {
          auto-local-bookmark = false;
          subprocess = true;
        };
      };
    };
  };
}
