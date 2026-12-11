{ inputs, ... }:
let
  # Farstep and the Ghidra SDK must use the toolchains pinned by 4evy/ai
  lock = builtins.fromJSON (builtins.readFile "${inputs.ai}/flake.lock");
  pin = name: lock.nodes.${lock.nodes.root.inputs.${name}}.locked;
  github =
    name:
    let
      src = pin name;
    in
    "github:${src.owner}/${src.repo}/${src.rev}";
in
{
  flake-file.inputs = {
    ai = {
      flake = false;
      url = "github:4evy/ai";
    };
    ai-bun2nix = {
      url = github "bun2nix";
      inputs = {
        nixpkgs.follows = "ai-nixpkgs";
        flake-parts.follows = "users-flake-parts";
        treefmt-nix.follows = "ai-treefmt-nix";
      };
    };
    ai-crane.url = github "crane";
    ai-ghidra-nix = {
      url = github "ghidra-nix";
      inputs.flake-parts.follows = "users-flake-parts";
    };
    ai-nixpkgs.url = (pin "nixpkgs").url;
    ai-rust-overlay = {
      url = github "rust-overlay";
      inputs.nixpkgs.follows = "ai-nixpkgs";
    };
    ai-treefmt-nix = {
      url = github "treefmt-nix";
      inputs.nixpkgs.follows = "ai-nixpkgs";
    };
  };
}
