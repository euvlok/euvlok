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
      # Use the 27.05 port until it lands on master
      # https://redirect.github.com/nix-community/stylix/pull/2570
      url = "github:nix-community/stylix/ed436c643ec853ec3d3ca4e8c685a9a33e6cee38";
    };
  };
}
