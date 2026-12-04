/**
  Write a standalone Python script using Python 3.15 on the host

  # Inputs

  `pkgs`
  : Nixpkgs with Python 3.15 on both the build and host platforms

  `name`
  : Store file name without a slash

  `options`
  : Nixpkgs Python writer options. Pass `{ }` for no libraries and the
    default lint check

  `text`
  : Python source code

  # Type
  ```
  writePython315 :: AttrSet -> String -> AttrSet -> String -> Derivation
  ```

  # Examples
  :::{.example}
  ## `writePython315` usage example
  ```nix
  writePython315 pkgs "hello" { } "print('hello')"
  => executable /nix/store/…-hello that prints hello
  ```
  :::
*/
pkgs:
pkgs.writers.makePythonWriter pkgs.python315 pkgs.python315.pkgs pkgs.buildPackages.python315.pkgs
