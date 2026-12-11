{ euvlokInputs }:
{
  config,
  lib,
  ...
}:
{
  imports = [
    (lib.modules.importApply ../catppuccin/options.nix { inherit euvlokInputs; })
    ./firefox.nix
  ];

  catppuccin.autoEnable = lib.modules.mkDefault config.catppuccin.enable;
}
