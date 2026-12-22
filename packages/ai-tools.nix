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
    overlays = [
      (
        _final: prev:
        prev.lib.attrsets.optionalAttrs prev.stdenv.hostPlatform.isLinux {
          # Sway 1.12 fails -Werror=switch on libinput 1.32 until ai-nixpkgs
          # updates
          sway-unwrapped =
            if prev.sway-unwrapped.version == "1.12" then
              prev.sway-unwrapped.overrideAttrs (old: {
                mesonFlags = prev.lib.lists.unique (
                  (old.mesonFlags or [ ]) ++ [ (prev.lib.strings.mesonBool "werror" false) ]
                );
              })
            else
              prev.sway-unwrapped;
        }
        // prev.lib.attrsets.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
          # write-darwin-bundle lacks a shebang, so bash handles ENOEXEC by re-entering
          # main() pre-exec in the forked child and crashing in CoreFoundation locale lookup
          # (<https://redirect.github.com/NixOS/nixpkgs/issues/570561>)
          writeDarwinBundle =
            if (prev.lib.trivial.functionArgs prev.writeDarwinBundle.override) ? writeScriptBin then
              prev.writeDarwinBundle.override { writeScriptBin = prev.writeShellScriptBin; }
            else
              prev.writeDarwinBundle;
        }
      )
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
    # Share the Darwin SDK and overlays; Linux uses the Ghidra project's own build pin
    ghidraPkgs =
      if pkgs.stdenv.hostPlatform.isDarwin then
        pkgs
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
