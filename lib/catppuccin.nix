{ lib, catppuccin }:
let
  sourceLocks = lib.trivial.importJSON (catppuccin + /pkgs/sources.json);

  /**
    Fetch a Catppuccin repository using the revision and hash pinned by
    catppuccin/nix, without reading a derivation output during evaluation

    # Inputs

    `repo`
    : Name of a repository under the Catppuccin GitHub organization, present in
      the Catppuccin input's source lock

    # Type

    ```nix
    fetchSource :: String -> AttrSet
    ```

    # Examples

    ```nix
    (fetchSource "palette").rev
    => sourceLocks.palette.rev
    ```
  */
  fetchSource =
    repo:
    let
      lock = sourceLocks.${repo};
    in
    fetchTree {
      type = "github";
      owner = "catppuccin";
      inherit repo;
      inherit (lock) rev;
      narHash = lock.hash;
    };
in
fetchSource
