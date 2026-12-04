{ euvlokInputs }:
{ lib, ... }:
let
  fetchCatppuccinSource = import ../../lib/catppuccin/sources.nix {
    inherit lib;
    inherit (euvlokInputs) catppuccin;
  };
  limineSource = fetchCatppuccinSource "limine";
in
{

  # Both upstream integrations read generated package outputs during module
  # evaluation. Their repositories already contain the same data, so keep the
  # upstream option logic and replace only the derivation-backed sources.
  catppuccin.sources = {
    limine = lib.modules.mkDefault "${limineSource}/themes";
    palette = lib.modules.mkDefault (fetchCatppuccinSource "palette");
  };
}
