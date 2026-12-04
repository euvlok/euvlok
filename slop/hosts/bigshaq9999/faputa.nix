{ pkgs, ... }: {
  imports = [ ../clients.nix ];
  home.packages = [
    pkgs.chatgpt
    pkgs.eupkgs.opencode
  ];
}
