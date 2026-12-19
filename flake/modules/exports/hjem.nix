{
  applyEuvlokInputs,
}:
{
  core = ../../../modules/hjem/core.nix;
  default = applyEuvlokInputs ../../../modules/hjem/common.nix;
  server = applyEuvlokInputs ../../../modules/hjem/server.nix;
  os = applyEuvlokInputs ../../../modules/hjem/os;
  catppuccin = {
    imports = [
      (applyEuvlokInputs ../../../modules/hjem/os)
      (applyEuvlokInputs ../../../modules/hjem/catppuccin)
    ];
  };
  catppuccin-gtk = {
    imports = [
      (applyEuvlokInputs ../../../modules/hjem/os)
      ../../../modules/hjem/catppuccin/gtk.nix
    ];
  };
  sops = applyEuvlokInputs ../../../modules/hjem/sops.nix;
  slop.imports = [
    ../../../modules/hjem/shell/alias-options.nix
    ../../../slop
  ];
  cli.imports = [
    ../../../modules/hjem/shell/alias-options.nix
    ../../../modules/hjem/cli
  ];
  chromium = applyEuvlokInputs ../../../modules/hjem/gui/chromium;
  firefox = applyEuvlokInputs ../../../modules/hjem/gui/firefox;
  gui = applyEuvlokInputs ../../../modules/hjem/gui;
  hyprland = ../../../modules/hjem/wm/hyprland;
  millennium = ../../../modules/hjem/gui/millennium;
  languages = {
    imports = [
      ../../../modules/hjem/languages
      ../../../modules/hjem/tui/mitos
      ../../../modules/hjem/gui/zed.nix
    ];
  };
  shell = ../../../modules/hjem/shell;
  terminal = ../../../modules/hjem/terminal;
  tui = ../../../modules/hjem/tui;
  wm = ../../../modules/hjem/wm;
  xdg = ../../../modules/hjem/xdg.nix;
  zellij = ../../../modules/hjem/tui/zellij;
}
