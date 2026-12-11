{
  config,
  lib,
  options,
  pkgs,
  ...
}:
{
  options.programs.bash.enable = lib.mkEnableOption "Bash" // {
    default = true;
  };
  config = lib.mkIf config.programs.bash.enable (
    lib.modules.mkMerge [
      {
        packages = [ pkgs.bashInteractive ];
        files = {
          ".profile".text = ". ${config.euvlok.home.shell.session}";
          ".bash_profile".text = ''
            . ~/.profile
            . ~/.bashrc
          '';
          ".bashrc".text = ''
            case $- in *i*) ;; *) return ;; esac
            . ${config.euvlok.home.shell.session}
            HISTFILE=${lib.strings.escapeShellArg "${config.xdg.state.directory}/bash/history"}
            mkdir -p -- "''${HISTFILE%/*}"
            HISTSIZE=10000
            HISTFILESIZE=100000
            shopt -s histappend extglob
            if (( BASH_VERSINFO[0] >= 4 )); then shopt -s globstar checkjobs; fi
            if [[ -z "''${BASH_COMPLETION_VERSINFO:-}" ]]; then
              . ${pkgs.bash-completion}/etc/profile.d/bash_completion.sh
            fi
            _saved_prompt="''${PROMPT_COMMAND:-}"
            . ${pkgs.vte}/etc/profile.d/vte.sh
            if declare -F __vte_prompt_command >/dev/null; then
              _euvlok_vte_prompt() { local result=$?; __vte_prompt_command; return "$result"; }
              PROMPT_COMMAND="''${_saved_prompt:+$_saved_prompt;}_euvlok_vte_prompt"
            fi
            unset _saved_prompt
            ${import ./integrations.nix {
              inherit config lib pkgs;
              shell = "bash";
            }}
          '';
        };
      }
      (lib.attrsets.optionalAttrs (options ? rum && options.rum ? environment) {
        # Bash sources euvlok.home.shell.session (which loads environment.loadEnv),
        # so Rum's warning about unloaded sessionVariables does not apply
        rum.environment.hideWarning = lib.modules.mkDefault true;
      })
    ]
  );
}
