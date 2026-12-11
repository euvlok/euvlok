{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.rum.programs.zsh;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  zshCacheDir = "${config.xdg.cache.directory}/zsh";
  zshConfigDir = "${config.xdg.config.directory}/zsh";
  zshStateDir = "${config.xdg.state.directory}/zsh";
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
    environment.sessionVariables.ZDOTDIR = lib.modules.mkDefault zshConfigDir;
    # Relocate Rum's default home-directory zsh files under ZDOTDIR; keep
    # ~/.zshenv on Linux so login shells without /etc/zshenv still pick up ZDOTDIR
    files = {
      ".zshenv" =
        if darwin then
          { enable = lib.modules.mkForce false; }
        else
          { source = lib.modules.mkForce config.euvlok.home.shell.session; };
      ".zshrc".enable = lib.modules.mkForce false;
    };
    xdg.config.files = {
      "zsh/.zshenv".source = config.euvlok.home.shell.session;
      "zsh/.zprofile" = lib.mkIf darwin {
        text = ". ${config.euvlok.home.shell.session}";
      };
      "zsh/.zshrc" = lib.mkIf (config.files.".zshrc".text != null) {
        inherit (config.files.".zshrc") text;
      };
    };
    rum.programs.zsh.initConfig = lib.mkMerge [
      (lib.mkBefore ''
        ZSH=${pkgs.oh-my-zsh}/share/oh-my-zsh
        ZSH_CACHE_DIR=${lib.escapeShellArg "${config.xdg.cache.directory}/oh-my-zsh"}
        ZSH_COMPDUMP=${lib.escapeShellArg "${zshCacheDir}/zcompdump"}-"''${HOST}-''${ZSH_VERSION}"
        mkdir -p -- "$ZSH_CACHE_DIR" ${lib.escapeShellArg zshCacheDir}
        plugins=(${lib.escapeShellArgs plugins})
        source "$ZSH/oh-my-zsh.sh"
        setopt autocd
        ${lib.optionalString (!darwin) ''
          HISTSIZE=10000
          SAVEHIST=10000
          HISTFILE=${lib.escapeShellArg "${zshStateDir}/history"}
          mkdir -p -- "''${HISTFILE:h}"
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
