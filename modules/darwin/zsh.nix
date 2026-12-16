{ config, ... }:
{
  programs.zsh = {
    enableAutosuggestions = true;
    enableFastSyntaxHighlighting = true;
    enableGlobalCompInit = false;
    histFile = "\${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history";

    shellInit = ''
      export SHELL_SESSIONS_DISABLE=1
      export ZDOTDIR="''${XDG_CONFIG_HOME:-$HOME/.config}/zsh"
    '';

    interactiveShellInit = ''
      HISTFILE="''${XDG_STATE_HOME:-$HOME/.local/state}/zsh/history"
      ZSH_CACHE_DIR="''${XDG_CACHE_HOME:-$HOME/.cache}/oh-my-zsh"
      ZSH_COMPDUMP="''${XDG_CACHE_HOME:-$HOME/.cache}/zsh/zcompdump-''${HOST}-''${ZSH_VERSION}"
      mkdir -p -- "''${HISTFILE:h}" "$ZSH_CACHE_DIR" "''${ZSH_COMPDUMP:h}"
    '';
  };
  hjem.users.${config.system.primary.user}.rum.programs.zsh.enable = true;
}
