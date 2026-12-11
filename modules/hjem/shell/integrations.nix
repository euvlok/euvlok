{
  config,
  lib,
  pkgs,
  shell,
}:
let
  enabled = name: config.rum.programs.${name}.enable or false;
  fish = shell == "fish";
  hook = command: if fish then "${command} | source" else ''eval "$(${command})"'';
  when = condition: text: lib.optionalString condition text;
  aliases = config.euvlok.home.shell.aliases // config.euvlok.home.shell.bourneAliases;
  zellij = config.programs.zellij or { };
  zellijIntegration = zellij."enable${lib.toSentenceCase shell}Integration" or false;
  ghosttyFile =
    {
      bash = "bash/ghostty.bash";
      zsh = "zsh/ghostty-integration";
      fish = "fish/vendor_conf.d/ghostty-shell-integration.fish";
    }
    .${shell};
in
lib.concatLines [
  (when (enabled "ghostty") (
    if fish then
      ''
        if test -r "$GHOSTTY_RESOURCES_DIR/shell-integration/${ghosttyFile}"
          source "$GHOSTTY_RESOURCES_DIR/shell-integration/${ghosttyFile}"
        end
      ''
    else
      ''
        if [[ -r "$GHOSTTY_RESOURCES_DIR/shell-integration/${ghosttyFile}" ]]; then
          source "$GHOSTTY_RESOURCES_DIR/shell-integration/${ghosttyFile}"
        fi
      ''
  ))
  (when (enabled "kitty")
    {
      bash = ''
        if [[ -n "$KITTY_INSTALLATION_DIR" ]]; then
          export KITTY_SHELL_INTEGRATION=no-rc
          source "$KITTY_INSTALLATION_DIR/shell-integration/bash/kitty.bash"
        fi
      '';
      zsh = ''
        if [[ -n "$KITTY_INSTALLATION_DIR" ]]; then
          export KITTY_SHELL_INTEGRATION=no-rc
          autoload -Uz -- "$KITTY_INSTALLATION_DIR/shell-integration/zsh/kitty-integration"
          kitty-integration
          unfunction kitty-integration
        fi
      '';
      fish = ''
        if set -q KITTY_INSTALLATION_DIR
          set -gx KITTY_SHELL_INTEGRATION no-rc
          source "$KITTY_INSTALLATION_DIR/shell-integration/fish/vendor_conf.d/kitty-shell-integration.fish"
          set -p fish_complete_path "$KITTY_INSTALLATION_DIR/shell-integration/fish/vendor_completions.d"
        end
      '';
    }
    .${shell}
  )
  (when (
    shell == "bash" && enabled "fzf"
  ) "source <(${lib.getExe config.rum.programs.fzf.package} --bash)")
  (when (config.euvlok.home.devenv.enable or false) (hook "${lib.getExe pkgs.devenv} hook ${shell}"))
  (when (shell == "bash" && enabled "direnv") (
    hook "${lib.getExe config.rum.programs.direnv.package} hook bash"
  ))
  (when (shell == "bash" && enabled "zoxide") (
    hook "${lib.getExe config.rum.programs.zoxide.package} init bash"
  ))
  # Rum does not guard prompt hooks for dumb terminals
  (when (enabled "starship") (
    if fish then
      ''
        if test "$TERM" != dumb
          ${hook "${lib.getExe config.rum.programs.starship.package} init fish"}
        end
      ''
    else
      ''
        if [[ "$TERM" != dumb ]]; then ${hook "${lib.getExe config.rum.programs.starship.package} init ${shell}${lib.optionalString (shell == "bash") " --print-full-init"}"}; fi
      ''
  ))
  (when (!fish) (
    lib.concatLines (
      lib.mapAttrsToList (name: value: "alias -- ${name}=${lib.escapeShellArg value}") aliases
    )
  ))
  (when (enabled "yazi") (
    if fish then
      ''
        function yy
          set -l tmp (mktemp -t yazi-cwd.XXXXX); or return
          command yazi $argv --cwd-file="$tmp"
          if read cwd < "$tmp"; and test -n "$cwd"; and test "$cwd" != "$PWD"
            builtin cd -- "$cwd"
          end
          command rm -f -- "$tmp"
        end
      ''
    else
      ''
        function yy() {
          local tmp cwd
          tmp=$(mktemp -t yazi-cwd.XXXXX) || return
          command yazi "$@" --cwd-file="$tmp"
          cwd=$(<"$tmp")
          if [[ -n "$cwd" && "$cwd" != "$PWD" ]]; then builtin cd -- "$cwd"; fi
          command rm -f -- "$tmp"
        }
      ''
  ))
  (when ((zellij.enable or false) && zellijIntegration) (
    if fish then
      ''
        if test "$TERM" != dumb
          ${hook "${lib.getExe pkgs.zellij} setup --generate-auto-start fish"}
        end
      ''
    else
      ''
        if [[ "$TERM" != dumb ]]; then ${hook "${lib.getExe pkgs.zellij} setup --generate-auto-start ${shell}"}; fi
      ''
  ))
]
