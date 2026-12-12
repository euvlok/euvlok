{
  applyEuvlokInputs,
  mkDesktopModule,
}:
{
  default = applyEuvlokInputs ../../../modules/nixos;
  amd = ../../../modules/nixos/amd.nix;
  audio = ../../../modules/nixos/audio.nix;
  boot = ../../../modules/nixos/boot.nix;
  cosmic = mkDesktopModule ../../../modules/nixos/cosmic.nix;
  gnome = mkDesktopModule ../../../modules/nixos/gnome.nix;
  hardware = ../../../modules/nixos/hardware.nix;
  hjem = applyEuvlokInputs ../../../modules/cross/hjem.nix;
  kmscon = ../../../modules/nixos/kmscon.nix;
  locale = ../../../modules/nixos/locale.nix;
  networking = ../../../modules/nixos/networking.nix;
  nix-ld = ../../../modules/nixos/nix/ld.nix;
  nix = ../../../modules/nixos/nix/nix.nix;
  nvidia = applyEuvlokInputs ../../../modules/nixos/nvidia.nix;
  plasma = mkDesktopModule ../../../modules/nixos/plasma.nix;
  pplx-decider = ../../../modules/nixos/pplx-decider;
  security = ../../../modules/nixos/security.nix;
  services = ../../../modules/nixos/services.nix;
  session-variables = mkDesktopModule ../../../modules/nixos/session.nix;
  sops = applyEuvlokInputs ../../../modules/cross/sops.nix;
  steam = ../../../modules/nixos/steam.nix;
  zram = ../../../modules/nixos/zram.nix;
}
