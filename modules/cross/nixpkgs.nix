{ euvlokInputs }:
{
  config,
  lib,
  ...
}:
let
  hostPlatform = config.nixpkgs.hostPlatform.system;
  buildPlatform = config.nixpkgs.buildPlatform.system or hostPlatform;
in
{
  options.euvlok.nixpkgs.unstableSource = lib.options.mkOption {
    type = lib.types.path;
    default = euvlokInputs.nixpkgs;
    description = "Top-level Nixpkgs store path imported as pkgs.unstable.";
  };

  config = {
    nixpkgs.config.allowUnfree = true;
    nixpkgs.overlays = [
      (import ../../overlay.nix {
        inherit hostPlatform buildPlatform;
        inputs = euvlokInputs;
        unstableSource = config.euvlok.nixpkgs.unstableSource;
      })
    ];
  };
}
