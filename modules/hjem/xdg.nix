{
  config,
  lib,
  pkgs,
  ...
}:
let
  cacheHome = config.xdg.cache.directory;
  configHome = config.xdg.config.directory;
  dataHome = config.xdg.data.directory;
  stateHome = config.xdg.state.directory;

  xdgSessionVariables = {
    XDG_CACHE_HOME = cacheHome;
    XDG_CONFIG_HOME = configHome;
    XDG_DATA_HOME = dataHome;
    XDG_STATE_HOME = stateHome;

    ANDROID_USER_HOME = "${dataHome}/android";
    ANSIBLE_GALAXY_CACHE_DIR = "${cacheHome}/ansible/galaxy_cache";
    ANSIBLE_HOME = "${dataHome}/ansible";
    BUNDLE_USER_CACHE = "${cacheHome}/bundle";
    BUNDLE_USER_CONFIG = "${configHome}/bundle";
    BUNDLE_USER_PLUGIN = "${dataHome}/bundle";
    BUN_INSTALL = "${dataHome}/bun";
    BUN_INSTALL_CACHE_DIR = "${cacheHome}/bun";
    CABAL_CONFIG = "${configHome}/cabal/config";
    CABAL_DIR = "${dataHome}/cabal";
    CARGO_HOME = "${dataHome}/cargo";
    COMPOSER_CACHE_DIR = "${cacheHome}/composer";
    COMPOSER_HOME = "${configHome}/composer";
    COURSIER_CACHE = "${cacheHome}/coursier";
    DENO_DIR = "${cacheHome}/deno";
    DENO_INSTALL_ROOT = "${dataHome}/deno";
    DOCKER_CONFIG = "${configHome}/docker";
    DOTNET_CLI_HOME = "${dataHome}/dotnet";
    GEM_HOME = "${dataHome}/gem";
    GEM_SPEC_CACHE = "${cacheHome}/gem";
    GHCUP_USE_XDG_DIRS = "1";
    GNUPGHOME = "${dataHome}/gnupg";
    GOBIN = "${dataHome}/go/bin";
    GOENV = "${configHome}/go/env";
    GOMODCACHE = "${cacheHome}/go/mod";
    GOPATH = "${dataHome}/go";
    GRADLE_USER_HOME = "${dataHome}/gradle";
    HEX_HOME = "${dataHome}/hex";
    INPUTRC = "${configHome}/readline/inputrc";
    IPYTHONDIR = "${configHome}/ipython";
    IRBRC = "${configHome}/irb/irbrc";
    JUPYTER_CONFIG_DIR = "${configHome}/jupyter";
    JUPYTER_DATA_DIR = "${dataHome}/jupyter";
    JUPYTER_RUNTIME_DIR = "${cacheHome}/jupyter";
    KUBECACHEDIR = "${cacheHome}/kube";
    KUBECONFIG = "${configHome}/kube/config";
    LESSHISTFILE = "${stateHome}/less/history";
    MIX_XDG = "true";
    MPLCONFIGDIR = "${configHome}/matplotlib";
    NODE_REPL_HISTORY = "${stateHome}/node/repl_history";
    NPM_CONFIG_USERCONFIG = "${configHome}/npm/npmrc";
    NUGET_PACKAGES = "${cacheHome}/NuGetPackages";
    OPAMROOT = "${dataHome}/opam";
    PGPASSFILE = "${configHome}/pg/pgpass";
    PGSERVICEFILE = "${configHome}/pg/pg_service.conf";
    PNPM_HOME = "${dataHome}/pnpm";
    PSQLRC = "${configHome}/pg/psqlrc";
    PSQL_HISTORY = "${stateHome}/psql/history";
    PUB_CACHE = "${cacheHome}/pub-cache";
    PYTHONPYCACHEPREFIX = "${cacheHome}/python";
    PYTHONUSERBASE = "${dataHome}/python";
    PYTHON_HISTORY = "${stateHome}/python/history";
    RUSTUP_HOME = "${dataHome}/rustup";
    SQLITE_HISTORY = "${stateHome}/sqlite/history";
    STACK_XDG = "1";
    TEXMFCONFIG = "${configHome}/texlive/texmf-config";
    TEXMFHOME = "${dataHome}/texmf";
    TEXMFVAR = "${cacheHome}/texlive/texmf-var";
    WGETRC = "${configHome}/wgetrc";
    WINEPREFIX = "${dataHome}/wineprefixes/default";
    YARN_CACHE_FOLDER = "${cacheHome}/yarn";
  };

  defaultSessionVariables = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) xdgSessionVariables;

  # Tools that write history files without creating missing parent directories
  stateDirectories = [
    "bash"
    "less"
    "node"
    "psql"
    "python"
    "sqlite"
  ];
in
{
  environment.sessionVariables = defaultSessionVariables;

  xdg = {
    config.files = {
      "npm/npmrc".text = ''
        cache=${cacheHome}/npm
        init-module=${configHome}/npm/config/npm-init.js
        logs-dir=${stateHome}/npm/logs
        prefix=${dataHome}/npm
      '';
      "readline/inputrc".text = ''
        $include /etc/inputrc
      '';
      "wgetrc".text = ''
        hsts-file = ${cacheHome}/wget-hsts
      '';
    }
    // lib.attrsets.optionalAttrs pkgs.stdenvNoCC.hostPlatform.isLinux {
      "environment.d/10-euvlok-xdg.conf".text =
        lib.strings.concatStringsSep "\n" (
          lib.attrsets.mapAttrsToList (name: value: "${name}=${value}") xdgSessionVariables
        )
        + "\n";
    };

    state.files = lib.attrsets.genAttrs' stateDirectories (
      directory: lib.attrsets.nameValuePair "${directory}/.keep" { text = ""; }
    );
  };
}
