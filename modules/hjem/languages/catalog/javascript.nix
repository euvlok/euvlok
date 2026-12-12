{
  lib,
  pkgs,
  prettierFormatter,
  cacheHome,
  configHome,
  dataHome,
  stateHome,
  sessionVariables,
  ...
}:
{
  sessionVariables = {
    BUN_INSTALL = "${dataHome}/bun";
    BUN_INSTALL_CACHE_DIR = "${cacheHome}/bun";
    BUN_RUNTIME_TRANSPILER_CACHE_PATH = "${cacheHome}/bun/transpiler";
    DENO_INSTALL_ROOT = "${dataHome}/deno";
    NODE_REPL_HISTORY = "${stateHome}/node/repl_history";
    NPM_CONFIG_USERCONFIG = "${configHome}/npm/npmrc";
    PNPM_HOME = "${dataHome}/pnpm";
    YARN_PREFIX = "${dataHome}/yarn";
  };
  binPaths = [
    sessionVariables.PNPM_HOME
    "${sessionVariables.PNPM_HOME}/bin"
    "${sessionVariables.BUN_INSTALL}/bin"
    "${sessionVariables.DENO_INSTALL_ROOT}/bin"
    "${dataHome}/npm/bin"
    "${sessionVariables.YARN_PREFIX}/bin"
  ];
  packages = lib.attrsets.attrValues {
    inherit (pkgs.unstable)
      nodejs
      bun
      deno
      yarn
      ;
    inherit (pkgs.unstable)
      sass
      pnpm
      eslint
      eslint_d
      prettier
      biome
      package-version-server
      typescript-language-server
      ;
  };
  mitos.languageServers = {
    typescript-language-server = {
      command = "typescript-language-server";
      args = [ "--stdio" ];
    };
    deno = {
      command = "deno";
      args = [ "lsp" ];
      config = {
        enable = true;
        lint = true;
        unstable = true;
        format.options.lineWidth = 120;
        format.options.indentWidth = 2;
        javascript.format.options.indentWidth = 4;
        typescript.format.options.indentWidth = 4;
        suggest.imports.hosts = {
          "https://deno.land" = true;
          "https://cdn.nest.land" = true;
          "https://crux.land" = true;
        };
        inlayHints = {
          enumMemberValues.enabled = true;
          functionLikeReturnTypes.enabled = true;
          parameterNames.enabled = "all";
          parameterTypes.enabled = true;
          propertyDeclarationTypes.enabled = true;
          variableTypes.enabled = true;
        };
      };
    };
  };
  mitos.languages = [
    {
      name = "javascript";
      auto-format = true;
      indent.tab-width = 4;
      indent.unit = "    ";
      language-servers = [ "deno" ];
    }
    {
      name = "css";
      auto-format = true;
      language-servers = [ "deno" ];
    }
    {
      name = "json";
      auto-format = true;
      indent.tab-width = 2;
      indent.unit = "  ";
      language-servers = [ "deno" ];
    }
    {
      name = "typescript";
      auto-format = true;
      indent.tab-width = 4;
      indent.unit = "    ";
      language-servers = [ "deno" ];
    }
  ];
  zed.extensions = [
    "astro"
    "css-modules-kit"
    "ejs"
    "ember"
    "html-jinja"
    "jinja2"
    "less"
    "nestjs-snippets"
    "pug"
    "react-typescript-snippets"
    "scss"
    "svelte"
    "svelte-snippets"
    "tailwind-theme"
    "vue"
    "vue-snippets"
  ];
  zed.languages = {
    "JavaScript" = {
      language_servers = [
        "typescript-language-server"
        "eslint"
        "biome"
      ];
      formatter = prettierFormatter "babel";
    };
    "TypeScript" = {
      language_servers = [
        "typescript-language-server"
        "eslint"
        "biome"
      ];
      formatter = prettierFormatter "typescript";
    };
    "TSX" = {
      language_servers = [
        "typescript-language-server"
        "eslint"
        "biome"
      ];
      formatter = prettierFormatter "typescript";
    };
  };
  zed.lsp = {
    "typescript-language-server".binary = {
      path = lib.meta.getExe pkgs.unstable.typescript-language-server;
      arguments = [ "--stdio" ];
    };
    biome.binary = {
      path = lib.meta.getExe pkgs.unstable.biome;
      arguments = [ "lsp-proxy" ];
    };
  };
}
