{
  pkgs,
  lib,
  xdg,
  sessionVariables,
}:
let
  cacheHome = xdg.cache.directory;
  configHome = xdg.config.directory;
  dataHome = xdg.data.directory;
  stateHome = xdg.state.directory;

  gradleHome = "${dataHome}/gradle";
  dotnetVariables = {
    DOTNET_CLI_HOME = "${dataHome}/dotnet";
    NUGET_PACKAGES = "${cacheHome}/nuget/packages";
    NUGET_HTTP_CACHE_PATH = "${cacheHome}/nuget/http";
    NUGET_PLUGINS_CACHE_PATH = "${cacheHome}/nuget/plugins";
  };

  versionMappings = {
    java =
      let
        versions = [
          "8"
          "11"
          "17"
          "21"
          "25"
        ];
      in
      lib.attrsets.genAttrs versions (version: pkgs.unstable."jdk${version}");

    dotnet =
      let
        versions = [
          "10"
          "11"
        ];
      in
      lib.attrsets.genAttrs versions (version: pkgs.unstable.dotnetCorePackages."sdk_${version}_0-bin");
  };

  /**
    Configure MitOS to format the current buffer with Prettier

    # Inputs

    `parser`
    : Prettier parser name. `prettier` must be on the editor's PATH

    # Type
    ```
    prettierFormatter :: String -> AttrSet
    ```

    # Examples
    :::{.example}
    ## `prettierFormatter` usage example
    ```nix
    (prettierFormatter "json").external.arguments
    => [ "--parser" "json" "--stdin-filepath" "{buffer_path}" ]
    ```
    :::
  */
  prettierFormatter = parser: {
    external = {
      command = "prettier";
      arguments = [
        "--parser"
        parser
        "--stdin-filepath"
        "{buffer_path}"
      ];
    };
  };
in
lib.filesystem.packagesFromDirectoryRecursive {
  directory = ./catalog;
  callPackage = lib.customisation.callPackageWith {
    inherit
      pkgs
      lib
      cacheHome
      configHome
      dataHome
      stateHome
      sessionVariables
      gradleHome
      dotnetVariables
      versionMappings
      prettierFormatter
      ;
  };
}
