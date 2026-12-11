{ inputs, lib }:
{
  nixpkgs.overlays = [
    (final: _: {
      aiTools = import ../../../packages/ai-tools.nix {
        inherit inputs;
        inherit (final.stdenv.hostPlatform) system;
      };
    })
  ];
  hjem.users.ashuramaru =
    { pkgs, ... }:
    {
      imports = [
        (lib.modules.importApply ./workspace.nix { inherit (inputs) ai; })
      ];
      euvlok.home.antigravity-cli.package = pkgs.eupkgs.antigravity-cli;
      packages = [ pkgs.eupkgs.omp ];
    };
}
