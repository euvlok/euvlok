{
  config,
  hjem-lib,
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
    DOCKER_CONFIG = "${configHome}/docker";
    GNUPGHOME = "${dataHome}/gnupg";
    INPUTRC = "${configHome}/readline/inputrc";
    KUBECACHEDIR = "${cacheHome}/kube";
    KUBECONFIG = "${configHome}/kube/config";
    LESSHISTFILE = "${stateHome}/less/history";
    PGPASSFILE = "${configHome}/pg/pgpass";
    PGSERVICEFILE = "${configHome}/pg/pg_service.conf";
    PSQLRC = "${configHome}/pg/psqlrc";
    PSQL_HISTORY = "${stateHome}/psql/history";
    SQLITE_HISTORY = "${stateHome}/sqlite/history";
    TEXMFCONFIG = "${configHome}/texlive/texmf-config";
    TEXMFHOME = "${dataHome}/texmf";
    TEXMFVAR = "${cacheHome}/texlive/texmf-var";
    WGETRC = "${configHome}/wgetrc";
    WINEPREFIX = "${dataHome}/wineprefixes/default";
  };

  defaultSessionVariables = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) xdgSessionVariables;

  managedVariables = xdgSessionVariables // (config.euvlok.home.languageSessionVariables or { });
  resolvedVariables = lib.attrsets.intersectAttrs managedVariables config.environment.sessionVariables;

  # Tools that write history files without creating missing parent directories
  stateDirectories = [
    "bash"
    "less"
    "psql"
    "sqlite"
  ];
in
{
  environment.sessionVariables = defaultSessionVariables;

  xdg = {
    config.files = {
      "readline/inputrc".text = ''
        $include /etc/inputrc
      '';
      "wgetrc".text = ''
        hsts-file = ${cacheHome}/wget-hsts
      '';
      "environment.d/10-euvlok-xdg.conf" = lib.modules.mkIf pkgs.stdenvNoCC.hostPlatform.isLinux {
        generator = lib.generators.toKeyValue { };
        value = lib.attrsets.mapAttrs (_: hjem-lib.toEnv) (
          lib.attrsets.filterAttrs (_: value: value != null) resolvedVariables
        );
      };
    };

    state.files = lib.attrsets.genAttrs' stateDirectories (
      directory: lib.attrsets.nameValuePair "${directory}/.keep" { text = ""; }
    );
  };
}
