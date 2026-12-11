{ config, ... }:
{
  programs.zsh = {
    enableAutosuggestions = true;
    enableFastSyntaxHighlighting = true;
  };
  hjem.users.${config.system.primaryUser}.rum.programs.zsh.enable = true;
}
