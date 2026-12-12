{
  flake-file.inputs = {
    codex-desktop-linux = {
      inputs.nixpkgs.follows = "users-nixpkgs";
      url = "github:ilysenko/codex-desktop-linux";
    };
  };
}
