/**
  Instantiate the macOS module with the configured Pared flake input

  # Inputs

  `args` (attribute set)
  : `euvlokInputs` (required)
    : Flake inputs containing `pared.darwinModules.default`

  # Type
  ```
  darwin :: { euvlokInputs :: AttrSet; } -> Module
  ```

  # Examples
  :::{.example}
  ## `darwin` usage example
  ```nix
  (darwin { inherit euvlokInputs; } { }).programs.pared.enable
  => true
  ```
  :::
*/
{ euvlokInputs }:
{ ... }:
{
  imports = [ euvlokInputs.pared.darwinModules.default ];

  programs.pared = {
    enable = true;
    defaultState = false;
  };
}
