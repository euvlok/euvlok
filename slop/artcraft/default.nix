{ inputs }:
{
  nixpkgs.overlays = [ inputs.artcraft.overlays.default ];
}
