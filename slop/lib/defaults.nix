/**
  Mark each leaf of a settings tree as an overridable module default

  # Inputs

  `lib`
  : Nixpkgs library

  `settings`
  : Settings attrset whose nested attrsets are traversed down to their leaves

  # Type
  ```
  mkSettingsDefaults :: Lib -> AttrSet -> AttrSet
  ```

  # Examples
  :::{.example}
  ## `mkSettingsDefaults` usage example
  ```nix
  mkSettingsDefaults lib { tui.show_tooltips = false; }
  => { tui.show_tooltips = lib.modules.mkDefault false; }
  ```
  :::
*/
lib: lib.attrsets.mapAttrsRecursive (_: lib.modules.mkDefault)
