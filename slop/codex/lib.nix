/**
  Share Codex paths, environment, and settings across Home Manager modules

  # Inputs

  `args` (attribute set)
  : `config` (required)
    : Evaluated Home Manager config with the Codex module

    `lib` (required)
    : Nixpkgs library

    `pkgs` (required)
    : Nixpkgs package set for the Home Manager host

  # Type
  ```
  codexLib :: { config :: AttrSet; lib :: Lib; pkgs :: AttrSet; } -> AttrSet
  ```

  # Examples
  :::{.example}
  ## `codexLib` usage example
  ```nix
  (codexLib { inherit config lib pkgs; }).configKeyDir
  => ".codex" # when config.home.preferXdgDirectories is false
  ```
  :::
*/
{
  config,
  lib,
  pkgs,
}:
let
  configDir =
    if config.home.preferXdgDirectories then
      "${config.xdg.configHome}/codex"
    else
      "${config.home.homeDirectory}/.codex";
in
{
  inherit configDir;

  environment = {
    CODEX_HOME = configDir;
  }
  // lib.attrsets.optionalAttrs (!pkgs.stdenvNoCC.hostPlatform.isDarwin) {
    CODEX_CLI_PATH = lib.meta.getExe config.euvlok.home.codex.package;
  };

  settings = lib.trivial.defaultTo { } config.programs.codex.settings;

  # Match Home Manager's file keys, including the leading slash for XDG
  # paths
  configKeyDir =
    if config.home.preferXdgDirectories then
      "${lib.strings.removePrefix config.home.homeDirectory config.xdg.configHome}/codex"
    else
      ".codex";
}
