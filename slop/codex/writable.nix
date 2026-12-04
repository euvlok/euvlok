{
  config,
  lib,
  pkgs,
  ...
}:
let
  codexLib = import ./lib.nix;
  cfg = config.euvlok.home.codex;
  inherit (codexLib { inherit config lib pkgs; }) configDir configKeyDir;
  # Home Manager merges the main config when mutableSettings is enabled
  # Profiles still need writable copies for app-server config/batchWrite
  configFileKeys =
    lib.attrsets.mapAttrs' (
      name: _: lib.attrsets.nameValuePair "${configKeyDir}/${name}.config.toml" null
    ) config.programs.codex.profiles
    // lib.attrsets.optionalAttrs (!config.programs.codex.mutableSettings) {
      "${configKeyDir}/config.toml" = null;
    };
  configFiles = lib.attrsets.filterAttrs (_: file: file.enable) (
    lib.attrsets.intersectAttrs configFileKeys config.home.file
  );
  writeConfig = pkgs.writeShellApplication {
    name = "codex-write-config";
    meta.mainProgram = "codex-write-config";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      destination=$2
      candidate=$(mktemp -- "$destination.XXXXXX")
      trap 'rm -f -- "$candidate"' EXIT
      install -m 600 -- "$1" "$candidate"
      mv -fT -- "$candidate" "$destination"
    '';
  };
  /**
    Render the activation command for a generated Home Manager config file

    # Inputs

    `file` (attribute set)
    : `source` (required)
      : Generated config file, coercible to a path string

      `target` (required)
      : Absolute destination or path relative to `config.home.homeDirectory`

    # Type
    ```
    copyConfig :: { source :: PathLike; target :: String; } -> String
    ```

    # Examples
    :::{.example}
    ## `copyConfig` usage example
    ```nix
    copyConfig { source = "/tmp/config"; target = "/home/me/.codex/config.toml"; }
    => "run ${lib.meta.getExe writeConfig} /tmp/config /home/me/.codex/config.toml\n"
    ```
    :::
  */
  copyConfig =
    file:
    let
      source = lib.strings.escapeShellArg (toString file.source);
      destination = lib.strings.escapeShellArg (
        if lib.strings.hasPrefix "/" file.target then
          file.target
        else
          "${config.home.homeDirectory}/${file.target}"
      );
    in
    ''
      run ${lib.meta.getExe writeConfig} ${source} ${destination}
    '';
in
{
  # The pinned Home Manager module uses /<relative XDG path> as file keys
  # Correct their default targets for configs, skills, hooks, and plugins
  options.home.file = lib.options.mkOption {
    type = lib.types.attrsOf (
      lib.types.submodule (
        { name, ... }:
        {
          config = lib.modules.mkIf cfg.enable {
            # Beat Home Manager's mkDefault target while allowing explicit
            # targets to win with their normal priority of 100
            target = lib.modules.mkIf (
              config.home.preferXdgDirectories && lib.strings.hasPrefix "${configKeyDir}/" name
            ) (lib.modules.mkOverride 900 "${configDir}/${lib.strings.removePrefix "${configKeyDir}/" name}");
            force = lib.modules.mkIf (lib.attrsets.hasAttr name configFileKeys) (lib.modules.mkDefault true);
          };
        }
      )
    );
  };

  config = lib.modules.mkIf cfg.enable {
    home.activation.codexWritableConfig = lib.hm.dag.entryAfter [
      "linkGeneration"
    ] (lib.strings.concatMapStrings copyConfig (lib.attrsets.attrValues configFiles));
  };
}
