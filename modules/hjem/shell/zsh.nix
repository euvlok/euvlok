{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.rum.programs.zsh;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  plugins =
    if darwin then
      [
        "colorize"
        "dotnet"
        "podman"
      ]
      ++ lib.filter (name: config.rum.programs.${name}.enable) [
        "direnv"
        "fzf"
        "git"
      ]
      ++ lib.optional (config.programs.ssh.enable or false) "ssh"
    else
      [
        "colorize"
        "dotnet"
        "gitfast"
        "podman"
        "ssh"
      ];
in
{
  config = lib.mkIf cfg.enable {
    # Rum already writes .zshenv for plain variables; include PATH and the SSH socket
    files.".zshenv".source = lib.mkForce config.euvlok.home.shell.session;
    files.".zprofile" = lib.mkIf darwin {
      text = ". ${config.euvlok.home.shell.session}";
    };
    rum.programs.zsh.initConfig = lib.mkMerge [
      (lib.mkBefore ''
        ZSH=${pkgs.oh-my-zsh}/share/oh-my-zsh
        ZSH_CACHE_DIR=${lib.escapeShellArg "${config.xdg.cache.directory}/oh-my-zsh"}
        mkdir -p -- "$ZSH_CACHE_DIR"
        plugins=(${lib.escapeShellArgs plugins})
        source "$ZSH/oh-my-zsh.sh"
        setopt autocd
        ${lib.optionalString (!darwin) ''
          HISTSIZE=10000
          SAVEHIST=10000
          HISTFILE=$HOME/.zsh_history
          setopt HIST_IGNORE_DUPS HIST_IGNORE_SPACE SHARE_HISTORY
          source ${pkgs.zsh-autosuggestions}/share/zsh-autosuggestions/zsh-autosuggestions.zsh
          source ${pkgs.zsh-fast-syntax-highlighting}/share/zsh/plugins/fast-syntax-highlighting/fast-syntax-highlighting.plugin.zsh
        ''}
        source ${pkgs.zsh-history-substring-search}/share/zsh-history-substring-search/zsh-history-substring-search.zsh
        bindkey '^[[A' history-substring-search-up
        bindkey '^[[B' history-substring-search-down
        source ${pkgs.zsh-nix-shell}/share/zsh-nix-shell/nix-shell.plugin.zsh
        ${lib.optionalString (!darwin || config.rum.programs.fzf.enable) ''
          source ${pkgs.zsh-fzf-tab}/share/fzf-tab/fzf-tab.plugin.zsh
        ''}
      '')
      (lib.mkOrder 1700 (
        import ./integrations.nix {
          inherit config lib pkgs;
          shell = "zsh";
        }
      ))
    ];
  };
}
