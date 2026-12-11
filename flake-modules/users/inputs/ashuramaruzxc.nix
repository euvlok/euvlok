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
    anime-cursors-source = {
      flake = false;
      url = "github:4evy/anime-cursors";
    };
    cursorgen-source = {
      flake = false;
      # anime-cursors requires the upstream 0.1.4 release, not the 0.1.3 fork
      url = "github:meanvoid/cursorgen/v0.1.4";
    };
    codex-desktop-linux = {
      inputs.nixpkgs.follows = "users-nixpkgs";
      url = "github:ilysenko/codex-desktop-linux";
    };
    disko-rpi = {
      inputs.nixpkgs.follows = "users-nixpkgs";
      url = "github:nvmd/disko/gpt-attrs";
    };
    ecolinker = {
      inputs = {
        flake-parts.follows = "users-flake-parts";
        nixpkgs.follows = "users-nixpkgs";
      };
      url = "github:v4rakh/ecolinker";
    };
    flatpak-declarative.url = "github:in-a-dil-emma/declarative-flatpak";
    nix-jetbrains-plugins = {
      inputs = {
        flake-compat.follows = "";
        nixpkgs.follows = "users-nixpkgs";
        systems.follows = "codex-desktop-linux/flake-utils/systems";
      };
      url = "github:nix-community/nix-jetbrains-plugins";
    };
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    nixos-raspberrypi = {
      inputs = {
        argononed.follows = "";
        nixos-images.follows = "";
        flake-compat.follows = "";
        nixpkgs.follows = "users-nixpkgs";
      };
      url = "github:nvmd/nixos-raspberrypi";
    };
    homebrew-core-source = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask-source = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    homebrew-crc-source = {
      url = "github:cfergeau/homebrew-crc";
      flake = false;
    };
  };
}
