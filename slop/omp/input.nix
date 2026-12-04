{
  flake-file.inputs = {
    ai = {
      # Keep AI's Nixpkgs pin for Farstep's Rust 1.99 toolchain
      inputs.flake-parts.follows = "users-flake-parts";
      inputs.nix-darwin.follows = "";
      url = "github:4evy/ai";
    };
  };
}
