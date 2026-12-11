{ euvlokInputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.tweezle;
  platform = if pkgs.stdenv.hostPlatform.isDarwin then "macos" else "linux";
in
{
  key = toString ./tweezle.nix;
  imports = [
    (euvlokInputs.tweezle + /nix/modules/options.nix)
    (euvlokInputs.tweezle + /addons/brave/nix/files.nix)
  ];

  config = lib.mkIf cfg.enable {
    packages = lib.optional (cfg.package != null) cfg.package;
    xdg.config.files = lib.mapAttrs (_: source: { inherit source; }) cfg.fileSources;
    euvlok.home.activation = lib.mkIf (cfg.activate && cfg.configFiles != { }) ''
      (
        export XDG_CONFIG_HOME=${lib.escapeShellArg config.xdg.config.directory}
        export XDG_DATA_HOME=${lib.escapeShellArg config.xdg.data.directory}
        export XDG_CACHE_HOME=${lib.escapeShellArg config.xdg.cache.directory}
        export XDG_STATE_HOME=${lib.escapeShellArg config.xdg.state.directory}
        cd ${lib.escapeShellArg config.directory}
        ${lib.concatMapAttrsStringSep "\n" (
          name: _:
          lib.escapeShellArgs [
            (lib.getExe cfg.package)
            "apply"
            "${config.xdg.config.directory}/tweezle/${name}.toml"
            "--platform"
            platform
          ]
        ) cfg.configFiles}
      )
    '';
  };
}
