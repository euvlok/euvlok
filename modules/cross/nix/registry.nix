{ euvlokInputs }:
{
  config,
  lib,
  ...
}:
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
      settings.nix-path = [ "nixpkgs=flake:nixpkgs" ];
    };
  };
}
