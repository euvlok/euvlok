{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  determinateNix = inputs.determinate.inputs.nix.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  name = "euvlok development shell";

  languages = {
    nix.enable = true;
    shell.enable = true;
  };

  packages =
    lib.attrsets.attrValues {
      inherit (pkgs)
        flamegraph
        git
        hyperfine
        jujutsu
        jq
        nix-index
        time
        ;
    }
    ++ [ determinateNix ]
    # The prefetch tool is for maintenance, not the development checks
    ++ lib.lists.optional (!config.devenv.isTesting) (
      pkgs.nix-prefetch-github.override {
        nix = determinateNix;
      }
    );

  enterTest = ''
    nix_version="$(nix --version)"
    case "$nix_version" in
      "nix (Determinate Nix "*) ;;
      *)
        echo "Expected Determinate Nix in development shell, got: $nix_version" >&2
        exit 1
        ;;
    esac
  '';

  git-hooks = {
    excludes = [ ".devenv" ];
    hooks = import ./devenv/hooks.nix { inherit lib pkgs; };
  };

  # Run checks on the submitted files instead of formatting them first
  tasks."devenv:treefmt:run".before = lib.modules.mkIf config.devenv.isTesting (
    lib.modules.mkForce [ ]
  );

  treefmt = {
    enable = true;
    config.programs.nixfmt.enable = true;
  };
}
