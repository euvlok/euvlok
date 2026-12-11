{ pkgs, ... }: {
  imports = [ ../clients.nix ];
  euvlok.home.claude-code.enable = true;
  packages = [
    pkgs.chatgpt
    pkgs.eupkgs.opencode
  ];
}
