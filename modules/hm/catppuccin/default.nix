{ euvlokInputs }:
{ lib, ... }:
let
  fetchCatppuccinSource = import ../../../lib/catppuccin/sources.nix {
    inherit lib;
    inherit (euvlokInputs) catppuccin;
  };
  paletteSource = fetchCatppuccinSource "palette";
  gituiSource = fetchCatppuccinSource "gitui";
  starshipSource = fetchCatppuccinSource "starship";
in
{

  imports = [
    (import ../../../slop.nix).homeManager.catppuccin
    (lib.modules.importApply ./firefox/firefox.nix { inherit paletteSource; })
    ./zen/browser.nix
  ];

  # These integrations read theme files during evaluation. Substitute
  # evaluator-native sources for catppuccin/nix's fetchFromGitHub derivations.
  catppuccin.sources = {
    gitui = lib.modules.mkDefault "${gituiSource}/themes";
    palette = lib.modules.mkDefault paletteSource;
    starship = lib.modules.mkDefault "${starshipSource}/themes";
  };
}
