{ isDarwin }:
{ lib, ... }:
let
  settings = {
    # Bound evaluator threads and concurrent cache unpacking separately
    eval-cores = lib.modules.mkDefault 1;
    max-substitution-jobs = lib.modules.mkDefault 2;

    # Reclaim only unrooted store paths when free space runs low
    min-free = lib.modules.mkDefault (8 * 1024 * 1024 * 1024);
    max-free = lib.modules.mkDefault (12 * 1024 * 1024 * 1024);

    use-xdg-base-directories = true;
    warn-dirty = false;

    # Preserve Determinate Nix's managed caches. nix.custom.conf is included
    # from its generated nix.conf, so bare list settings would replace the
    # managed values instead of extending them
    #
    # Let remote builders use the same binary caches as the coordinator
    builders-use-substitutes = true;
    extra-substituters = [
      "https://catppuccin.cachix.org"
      "https://devenv.cachix.org"
      "https://hyprland.cachix.org"
      "https://nix-community.cachix.org"
      "https://nixos-raspberrypi.cachix.org"
      "https://cache.nixos-cuda.org"
      "https://cache.flox.dev"
    ];
    extra-trusted-public-keys = [
      "catppuccin.cachix.org-1:noG/4HkbhJb+lUAdKrph6LaozJvAeEEZj4N732IysmU="
      "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw="
      "hyprland.cachix.org-1:a7pgxzMz7+chwVL3/pzj6jIBMioiJM7ypFP8PwtkuGc="
      "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs="
      "nixos-raspberrypi.cachix.org-1:4iMO9LXa8BqhU+Rpg6LQKiGa2lsNh/j2oiYLNOQ5sPI="
      "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M="
      "flox-cache-public-1:7F4OyH7ZCnFhcze3fJdfyXYLQw/aV7GEed86nQ7IsOs="
    ];
  };
in
{

  config =
    if isDarwin then
      {
        # The Determinate nix-darwin module disables nix-darwin's Nix config
        # writer. Put all custom settings in its supported include instead
        determinateNix.customSettings = settings;
      }
    else
      {
        nix.settings = settings // {
          # Do not mix the global registry with the locked per-host registry
          flake-registry = "";
        };

        # Channels are imperative state; flake inputs are the source of truth
        nix.channel.enable = false;
      };
}
