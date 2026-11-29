{
  flake-file.inputs = {
    bootvine = {
      inputs.flake-parts.follows = "flake-parts";
      inputs.nixpkgs.follows = "nixpkgs";
      url = "git+https://codeberg.org/wvhulle/bootvine";
    };
    tweezle.inputs.flake-parts.follows = "flake-parts";
    tweezle.inputs.home-manager.follows = "home-manager";
    tweezle.inputs.nix-darwin.follows = "nix-darwin";
    tweezle.inputs.nixpkgs.follows = "nixpkgs";
    tweezle.url = "github:4evy/tweezle";
    catppuccin.inputs.nixpkgs.follows = "nixpkgs";
    catppuccin.url = "github:catppuccin/nix";
    nixcord.inputs.home-manager.follows = "home-manager";
    nixcord.inputs.nix-darwin.follows = "nix-darwin";
    nixcord.inputs.nixpkgs.follows = "nixpkgs";
    nixcord.inputs.nixpkgs-ci.follows = "nixcord/nixpkgs-packages";
    nixcord.inputs.nixpkgs-packages.follows = "nixpkgs-unstable";
    nixcord.inputs.treefmt-nix.follows = "";
    nixcord.url = "github:4evy/nixcord";
    nvidia-patch.flake = false;
    nvidia-patch.url = "github:icewind1991/nvidia-patch-nixos";
    pared.inputs.nixpkgs.follows = "nixpkgs";
    pared.url = "github:4evy/pared";
    raycast.inputs.nixpkgs.follows = "nixpkgs";
    raycast.url = "github:4evy/raycast";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    zen-browser.flake = false;
    zen-browser.url = "github:0xc000022070/zen-browser-flake";
  };
}
