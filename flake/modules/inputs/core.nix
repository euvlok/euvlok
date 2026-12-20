{
  flake-file.inputs = {
    # Keep Determinate's build pins, but omit upstream dev tooling and test fixtures
    determinate.inputs.nix.inputs = {
      flake-parts.follows = "";
      git-hooks-nix.follows = "";
      nixpkgs-23-11.follows = "";
      nixpkgs-regression.follows = "";
    };
    determinate.url = "https://flakehub.com/f/DeterminateSystems/determinate/=3.24.5";
    eupkgs.inputs.nixpkgs.follows = "nixpkgs";
    eupkgs.url = "github:euvlok/pkgs";
    flake-schemas.url = "https://flakehub.com/f/DeterminateSystems/flake-schemas/*.tar.gz";
    hjem.inputs.nixpkgs.follows = "nixpkgs";
    hjem.url = "github:feel-co/hjem";
    hjem-rum = {
      url = "github:snugnug/hjem-rum";
      inputs = {
        hjem.follows = "hjem";
        nixpkgs.follows = "nixpkgs";
      };
    };
    nix-darwin.inputs.determinate.follows = "determinate";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-darwin.url = "github:4evy/ndw";
    nixpkgs.url = "https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.zst";
    nixpkgs-stable.url = "https://channels.nixos.org/nixos-26.11/nixexprs.tar.zst";

    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-file.url = "github:denful/flake-file";
  };
}
