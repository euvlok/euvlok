{
  config,
  lib,
  pkgs,
  ...
}:
let
  paths = [
    "${config.directory}/.local/bin"
    "${config.xdg.data.directory}/pnpm"
  ]
  ++ map (directory: "${config.xdg.data.directory}/${directory}/bin") [
    "bun"
    "cargo"
    "deno"
    "gem"
    "go"
    "npm"
    "python"
    "yarn"
  ];
in
{
  imports = [
    ./alias-options.nix
    ./aliases.nix
    ./bash.nix
    ./fish.nix
    ./nushell.nix
    ./starship.nix
    ./zsh.nix
  ];
  options.euvlok.home.shell = {
    session = lib.mkOption {
      type = lib.types.path;
      readOnly = true;
      description = "POSIX startup script for this user's environment";
    };
  };
  config.euvlok.home.shell.session = pkgs.writeText "user-session.sh" ''
    . ${config.environment.loadEnv}
    for _dir in ${lib.escapeShellArgs (lib.reverseList paths)}; do
      case ":$PATH:" in
        *":$_dir:"*) ;;
        *) PATH="$_dir:$PATH" ;;
      esac
    done
    unset _dir
    export PATH
    ${lib.optionalString (config.services.ssh-agent.enable or false) ''
      if [ -z "''${SSH_AUTH_SOCK:-}" ] || [ -z "''${SSH_CONNECTION:-}" ]; then
        ${config.services.ssh-agent.init}
      fi
    ''}
  '';
}
