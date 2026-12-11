{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Only import managed variables; Nushell owns its typed environment and PATH
  sessionKeys =
    builtins.attrNames config.environment.sessionVariables
    ++ [ "PATH" ]
    ++ lib.optional (config.services.ssh-agent.enable or false) "SSH_AUTH_SOCK";
  session = pkgs.writeShellScript "nu-session" ''
    . ${config.euvlok.home.shell.session}
    exec ${lib.getExe pkgs.jq} -n --argjson keys ${lib.escapeShellArg (builtins.toJSON sessionKeys)} \
      'env | with_entries(select(.key as $k | $keys | index($k))) | .PATH |= split(":")'
  '';
in
{
  config = lib.mkIf config.rum.programs.nushell.enable {
    # Nushell on macOS defaults to Application Support unless XDG_CONFIG_HOME is set
    files."Library/Application Support/nushell/config.nu" = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      source = "${config.xdg.config.directory}/nushell/config.nu";
      followSymlinks = false;
    };
    rum.programs.nushell = {
      aliases = lib.mapAttrs (_: lib.mkDefault) (
        removeAttrs config.euvlok.home.shell.aliases [
          ".3"
          ".4"
          ".5"
          "cd"
          "dc"
        ]
      );
      # env.nu stays user-owned. Import the typed session and preserve hooks
      # that would be replaced by Rum's direnv PWD hook
      extraConfig = lib.mkMerge [
        (lib.mkBefore "^${session} | from json | load-env")
        (lib.concatLines [
          (lib.optionalString (config.euvlok.home.devenv.enable or false) ''
            source ${
              pkgs.runCommand "devenv-init.nu" { } ''HOME=$TMPDIR ${lib.getExe pkgs.devenv} hook nu > "$out"''
            }
          '')
          (lib.optionalString config.rum.programs.direnv.enable ''
            $env.config.hooks.pre_prompt = ($env.config.hooks.pre_prompt | append {||
              let changes = (^${lib.getExe pkgs.direnv} export json | from json | default {})
              for key in ($changes | columns) {
                let value = ($changes | get $key)
                if $value == null {
                  hide-env --ignore-errors $key
                } else {
                  load-env { $key: (if $key == PATH { $value | split row (char esep) } else { $value }) }
                }
              }
            })
          '')
          (lib.optionalString (config.rum.programs.yazi.enable or false) ''
            def --env yy [...args] {
              let tmp = (mktemp -t yazi-cwd.XXXXX)
              ^yazi ...$args --cwd-file $tmp
              let cwd = (open --raw $tmp)
              if $cwd != "" and $cwd != $env.PWD { cd $cwd }
              ^${pkgs.coreutils}/bin/rm -f -- $tmp
            }
          '')
        ])
        # Nushell resolves aliases when parsing; z must already be defined
        (lib.mkOrder 1600 (
          lib.optionalString config.rum.programs.zoxide.enable ''
            alias cd = z
            alias dc = z
          ''
        ))
      ];
    };
  };
}
