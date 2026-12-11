/**
  Emit a Hjem post-link action that runs on first use and whenever the
  selected source paths change. Record the fingerprint only after success

  `onChange :: ModuleArgs -> String -> [StorePath] -> Shell -> Shell`

  After the module arguments, pass a unique stamp name, the managed sources
  to watch, and the Bash action. For example, `onChange args "bar" [ css ]
  "reload-bar"` => an action that skips `reload-bar` if `css` is unchanged
*/
{
  config,
  lib,
  pkgs,
  ...
}:
name: sources: action:
let
  inputs = pkgs.writeText "${name}-reload-inputs" (
    lib.strings.concatMapStringsSep "\n" toString sources
  );
  state = "${config.xdg.state.directory}/hjem/desktop-reloads";
in
''
  (
    state=${lib.strings.escapeShellArg state}
    mark="$state/${name}"
    if [ "$(readlink "$mark")" != '${inputs}' ]; then
      ${action}
      mkdir -p -- "$state"
      ln -sfn -- '${inputs}' "$mark"
    fi
  )
''
