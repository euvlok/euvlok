{
  pkgs,
  ghidra,
  ghidraPkgs,
}:
let
  inherit (pkgs) lib;
  profile = lib.evalModules {
    specialArgs = { inherit pkgs ghidraPkgs; };
    modules = [
      (pkgs.path + "/nixos/modules/misc/assertions.nix")
      "${ghidra}/modules/common.nix"
      "${ghidra}/modules/client.nix"
      "${ghidra}/modules/services/options.nix"
      (import "${ghidra}/modules/packages.nix" { packageOption = [ "packages" ]; })
      ({ ghidraPackages, ... }: {
        options.packages = lib.options.mkOption { type = lib.types.listOf lib.types.package; };
        config.programs.ghidra = {
          enable = true;
          # Keep the upstream AI bundle's Gradle fix for symlinked release JARs
          package = ghidraPackages.ghidra.overrideAttrs (previous: {
            postInstall = (previous.postInstall or "") + ''
              # Exclude release JARs by their client paths before resolving symlinks
              script="$out/lib/ghidra/support/buildExtension.gradle"
              substitute "$script" "$TMPDIR/buildExtension.gradle" \
                --replace-fail 'fileAbsPath.startsWith(ghidraInstallDir)' \
                  'fileTreeElement.file.toPath().startsWith(ghidraInstallDir) || fileAbsPath.startsWith(ghidraInstallDir)'
              mv -f "$TMPDIR/buildExtension.gradle" "$script"
            '';
          });
        };
      })
    ];
  };
  inherit (profile.config) assertions warnings packages;
  inherit (profile.config.programs.ghidra) ai;
in
lib.asserts.checkAssertWarn assertions warnings (
  pkgs.buildEnv {
    name = "ghidra-suite";
    paths = packages;
    passthru = {
      inherit (ai.enabledServers.ghidra) command;
      inherit (ai.clients.omp) runtimeEnvironment;
      startupTimeout = ai.backend.startupTimeout + 30;
    };
    meta.mainProgram = "ghidra";
  }
)
