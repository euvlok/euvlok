{
  flake-file.inputs = {
    ai = {
      # Keep AI's Nixpkgs pin for Farstep's Rust 1.99 toolchain
      inputs.flake-parts.follows = "users-flake-parts";
      inputs.nix-darwin.follows = "";
      url = "github:4evy/ai";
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
