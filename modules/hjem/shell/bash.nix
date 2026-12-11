{
  config,
  lib,
  pkgs,
  ...
}:
{
  options.programs.bash.enable = lib.mkEnableOption "Bash" // {
    default = true;
  };
  config = lib.mkIf config.programs.bash.enable {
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
  };
}
