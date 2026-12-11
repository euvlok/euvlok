{ applyEuvlokInputs, euvlokInputs }:
{
  default = applyEuvlokInputs ../../../modules/darwin;
  apple-intelligence = (import ../../../slop.nix).darwin { inherit euvlokInputs; };
  hjem = applyEuvlokInputs ../../../modules/cross/hjem.nix;
  nix = ../../../modules/darwin/nix.nix;
  sops = applyEuvlokInputs ../../../modules/darwin/sops.nix;
  system = ../../../modules/darwin/system.nix;
  zsh = ../../../modules/darwin/zsh.nix;
}
