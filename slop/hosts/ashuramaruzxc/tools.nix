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
      euvlok.home = {
        antigravity-cli.package = pkgs.eupkgs.antigravity-cli;
        antigravity-hub = {
          enable = true;
          remoteDebuggingPort = 9222;
        };
      };
      catppuccin.antigravity-hub.fonts = {
        sans = "\"Atkinson Hyperlegible Next\", -apple-system, BlinkMacSystemFont, sans-serif";
        mono = "\"Berkeley Maple NF\", \"Maple Mono NF CN\", ui-monospace, monospace";
      };
    };
}
