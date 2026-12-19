{
  flake-file.inputs = {
    hyprsm = {
      inputs.nixpkgs.follows = "users-nixpkgs";
      url = "github:hyprwm/hyprsm";
    };
    spicetify-nix = {
      inputs = {
        nixpkgs.follows = "users-nixpkgs";
        systems.follows = "codex-desktop-linux/flake-utils/systems";
      };
      url = "github:Gerg-L/spicetify-nix";
    };
    stylix = {
      inputs = {
        flake-parts.follows = "users-flake-parts";
        nixpkgs.follows = "users-nixpkgs";
        systems.follows = "codex-desktop-linux/flake-utils/systems";
      };
      url = "github:danth/stylix";
    };
  };
}
