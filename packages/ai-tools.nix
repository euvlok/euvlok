{ inputs, system }:
let
  inherit (inputs) ai;
  nixpkgs = inputs.ai-nixpkgs;
  pkgs = import nixpkgs {
    inherit system;
    config.allowUnfreePredicate =
      package:
      builtins.elem (nixpkgs.lib.getName package) [
        "chatgpt"
        "farstep-sky"
        "claude-code"
      ];
  };
  rustVersion = (pkgs.lib.importTOML "${ai}/Cargo.toml").workspace.package.rust-version;
  packages = import "${ai}/tools/nix/packages/packages.nix" {
    inherit nixpkgs;
    bun2nix = inputs.ai-bun2nix;
    crane = inputs.ai-crane;
    ghidra-nix = inputs.ai-ghidra-nix;
    rustFor = p: (p.extend inputs.ai-rust-overlay.overlays.default).rust-bin.stable.${rustVersion};
    # Only the replaced suite below uses this required upstream argument
    home-manager = throw "Use the package-only Ghidra suite";
  } pkgs;
  ghidra-suite = import ./ghidra-suite.nix {
    inherit pkgs;
    ghidra = inputs.ai-ghidra-nix;
    # Share the Darwin SDK; Linux uses the Ghidra project's own build pin
    ghidraPkgs =
      if pkgs.stdenv.hostPlatform.isDarwin then
        nixpkgs.legacyPackages.${system}
      else
        import inputs.ai-ghidra-nix.inputs.nixpkgs {
          inherit system;
          config = { };
        };
  };
in
packages
// {
  inherit ghidra-suite;
  # Prefer the configured CLI launchers and Bun in the user profile
  ai-tools = pkgs.lib.meta.lowPrio (packages.ai-tools.override { inherit ghidra-suite; });
  farstep = pkgs.lib.meta.lowPrio packages.farstep;
}
