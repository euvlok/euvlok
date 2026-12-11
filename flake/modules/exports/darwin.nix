{ applyEuvlokInputs }:
{
  default = applyEuvlokInputs ../../../modules/darwin;
  apple-intelligence = applyEuvlokInputs ../../../slop/apple/intelligence.nix;
  hjem = applyEuvlokInputs ../../../modules/cross/hjem.nix;
  nix = ../../../modules/darwin/nix.nix;
  sops = applyEuvlokInputs ../../../modules/darwin/sops.nix;
  system = ../../../modules/darwin/system.nix;
  xdg = ../../../modules/darwin/xdg.nix;
  zsh = ../../../modules/darwin/zsh.nix;
}
