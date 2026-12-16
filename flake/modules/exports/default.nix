{ inputs }:
{
  config,
  lib,
  ...
}:
let
  /**
    Partially apply a repository module with only the provider inputs

    # Inputs

    `module`
    : Module file with an outer `euvlokInputs` argument

    # Type

    ```
    applyEuvlokInputs :: Path -> Module
    ```

    # Examples
    :::{.example}
    ## Publish a module that takes only the provider inputs

    ```nix
    applyEuvlokInputs ../../../modules/cross/sops.nix
    => a module with euvlokInputs bound to the provider inputs
    ```

    :::
  */
  applyEuvlokInputs = module: lib.modules.importApply module { euvlokInputs = inputs; };

  /**
    Include the shared services alongside a desktop-specific NixOS module

    # Inputs

    `module`
    : Desktop-specific NixOS module or path

    # Type

    ```
    mkDesktopModule :: Module -> Module
    ```

    # Examples
    :::{.example}
    ## Compose the GNOME module with shared services

    ```nix
    (mkDesktopModule ../../../modules/nixos/gnome.nix).imports
    => [ ../../../modules/nixos/services.nix ../../../modules/nixos/gnome.nix ]
    ```

    :::
  */
  mkDesktopModule = module: {
    imports = [
      ../../../modules/nixos/services.nix
      module
    ];
  };

  moduleCatalogs = {
    nixos = import ./nixos.nix {
      inherit applyEuvlokInputs mkDesktopModule;
    };
    darwin = import ./darwin.nix {
      inherit applyEuvlokInputs;
    };
    hjem = lib.attrsets.mapAttrs (_: module: {
      imports = [
        {
          key = "${inputs.hjem-rum}/modules/hjem.nix";
          imports = [ inputs.hjem-rum.hjemModules.default ];
        }
        ../../../modules/hjem/core.nix
        module
      ];
    }) (import ./hjem.nix { inherit applyEuvlokInputs; });
  };
in
{
  config.flake = {
    # flake.modules owns the class/location wrappers and merges additions
    # made by downstream flake modules
    modules = moduleCatalogs;

    # Conventional aliases reuse the merged catalogs for consumers and hosts
    nixosModules = config.flake.modules.nixos;
    darwin.modules = config.flake.modules.darwin;
    darwinModules = config.flake.modules.darwin;
    hjemModules = config.flake.modules.hjem;
  };
}
