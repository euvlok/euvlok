{ inputs }:
{
  hjemConfiguration = import ./hjem.nix { inherit inputs; };
  overlays = import ./overlays.nix { inherit inputs; };
}
