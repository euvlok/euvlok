{ pkgs, ... }: {
  euvlok.home.antigravity-cli.enable = true;
  euvlok.home.codex.enable = true;
  programs.antigravity = {
    enable = true;
    package = pkgs.antigravity-ide-fhs;
  };
}
