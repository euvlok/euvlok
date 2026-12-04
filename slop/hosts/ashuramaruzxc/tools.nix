{ inputs, lib }: {
  nixpkgs.overlays = [
    (final: _: {
      aiTools =
        let
          # Keep 4evy/ai's runtime and Home Manager integrations
          packages = inputs.ai.packages.${final.stdenv.hostPlatform.system};
        in
        packages
        // {
          # Prefer the configured Codex, Claude and omp launchers in the profile
          ai-tools = lib.meta.lowPrio packages.ai-tools;
          # Prefer the configured Bun over Farstep's bundled runtime in the profile
          farstep = lib.meta.lowPrio packages.farstep;
        };
    })
  ];
  home-manager.users.ashuramaru =
    { pkgs, ... }:
    {
      euvlok.home.antigravity-cli.package = pkgs.eupkgs.antigravity-cli;
      home.packages = [ pkgs.eupkgs.omp ];
    };
}
