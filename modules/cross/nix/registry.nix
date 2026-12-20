{ euvlokInputs }:
{
  _class,
  config,
  lib,
  ...
}:
let
  nixPath = "nixpkgs=flake:nixpkgs";
in
{
  options.euvlok.nix.registryInputs = lib.options.mkOption {
    type = lib.types.attrsOf (lib.types.addCheck lib.types.raw (lib.types.isType "flake"));
    default = {
      inherit (euvlokInputs) nixpkgs;
    };
    description = "Locked flake inputs exposed through the system Nix registry.";
  };

  config = {
    assertions = [
      {
        assertion = config.euvlok.nix.registryInputs ? nixpkgs;
        message = "euvlok.nix.registryInputs must contain nixpkgs for NIX_PATH.";
      }
    ];
    euvlok.nix = {
      registry = lib.attrsets.mapAttrs (
        _: flake: lib.modules.mkDefault { inherit flake; }
      ) config.euvlok.nix.registryInputs;
      settings.nix-path = lib.modules.mkIf (_class == "nixos") [ nixPath ];
    };
    # Determinate manages nix-path on macOS, so set the client override instead
    environment.variables.NIX_PATH = lib.modules.mkIf (_class == "darwin") nixPath;
  };
}
