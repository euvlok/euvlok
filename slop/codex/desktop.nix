{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ../lib.nix) mkSettingsDefaults;
  inherit (import ./lib.nix) codexLib;

  cfg = config.euvlok.home.codex;
  isDarwin = pkgs.stdenvNoCC.hostPlatform.isDarwin;
  inherit (codexLib { inherit config lib pkgs; })
    environment
    settings
    ;

  desktopPackage = lib.lists.findFirst (
    package: (package.meta.mainProgram or "") == "codex-desktop"
  ) null config.home.packages;
  chatgptPackage = lib.lists.findFirst (
    package: lib.strings.getName package == "chatgpt"
  ) null config.home.packages;
  bundledChatgpt =
    if isDarwin then
      null
    else if chatgptPackage != null then
      chatgptPackage
    else
      pkgs.callPackage ../chatgpt.nix { };

  resources = cfg.desktop.resourcesPath;
  desktopAvailable = cfg.desktop.enable && resources != null;
  heliumEnabled =
    desktopAvailable && cfg.desktop.helium.enable && lib.lists.elem "chrome" enabledPluginNames;
  compatibilityRoot = "${cfg.desktop.pluginsPackage}/plugins";
  nodeModules = "${resources}/cua_node/lib/node_modules";
  browserService =
    if heliumEnabled then
      "${compatibilityRoot}/chrome/scripts/browser-service.mjs"
    else
      "${resources}/plugins/openai-bundled/plugins/browser/scripts/browser-service.mjs";

  marketplaceName = "euvlok-chatgpt-bundled";
  pluginNames = [
    "codex-app-tools"
    "sites"
    "browser"
    "chrome"
    "computer-use"
    "deep-research"
    "user-writing"
    "visualize"
    "latex"
  ];
  # Installing a plugin enables it, so honour the final per-plugin
  # settings when selecting plugins for activation
  enabledPluginNames = lib.lists.filter (
    name: settings.plugins."${name}@${marketplaceName}".enabled or false
  ) pluginNames;

  nodeRepl = pkgs.writeShellApplication {
    name = "codex-node-repl";
    meta.mainProgram = "codex-node-repl";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      services="''${NODE_REPL_TRUSTED_SERVICES:-}"
      browser=$(jq -er '.browser | select(type == "string")' <<< "$services") || browser=
      if [[ -n "$browser" ]]; then
        browser=$(realpath -m "$browser")
        codexHome=$(realpath -m "''${CODEX_HOME:-$HOME/.codex}")
        case "$browser" in
          ${
            lib.strings.concatMapStringsSep "|" lib.strings.escapeShellArg (
              # Without Helium both paths name the bundled browser service
              lib.lists.unique [
                browserService
                "${resources}/plugins/openai-bundled/plugins/browser/scripts/browser-service.mjs"
              ]
            )
          }|"$codexHome"/plugins/cache/openai-bundled/browser/*/scripts/browser-service.mjs|"$codexHome"/plugins/cache/openai-bundled/chrome/*/scripts/browser-service.mjs|"$codexHome"/plugins/cache/${marketplaceName}/browser/*/scripts/browser-service.mjs|"$codexHome"/plugins/cache/${marketplaceName}/chrome/*/scripts/browser-service.mjs)
            if [[ -n "''${CODEX_BROWSER_SERVICE:-}" ]]; then
              browser="$CODEX_BROWSER_SERVICE"
              [[ -f "$browser" ]]
              NODE_REPL_TRUSTED_SERVICES=$(jq -c --arg browser "$browser" '.browser = $browser' <<< "$services")
              export NODE_REPL_TRUSTED_SERVICES
            fi
            # Plugin overrides need their colocated modules in the kernel
            pluginDir=$(dirname "$browser")
            export NODE_REPL_NODE_MODULE_DIRS="$pluginDir''${NODE_REPL_NODE_MODULE_DIRS:+:$NODE_REPL_NODE_MODULE_DIRS}"
            export NODE_REPL_TRUSTED_CODE_PATHS="$pluginDir''${NODE_REPL_TRUSTED_CODE_PATHS:+:$NODE_REPL_TRUSTED_CODE_PATHS}"
            ;;
        esac
      fi
      ${lib.strings.optionalString isDarwin ''
        if [[ -n "''${CODEX_NODE_REPL_APP_BUNDLE:-}" ]]; then
          /usr/bin/codesign --verify --strict "$CODEX_NODE_REPL_APP_BUNDLE"
          # Sky checks the broker's parent signature
          exec "$CODEX_NODE_REPL_APP_BUNDLE/Contents/MacOS/codex" \
            sandbox -P :danger-full-access -- \
            ${lib.strings.escapeShellArg "${resources}/cua_node/bin/node_repl"} "$@"
        fi
      ''}
      exec ${lib.strings.escapeShellArg "${resources}/cua_node/bin/node_repl"} "$@"
    '';
  };

  syncPlugins = pkgs.writeShellApplication {
    name = "codex-sync-bundled-plugins";
    meta.mainProgram = "codex-sync-bundled-plugins";
    runtimeInputs = [ pkgs.jq ];
    runtimeEnv = environment;
    text = ''
      # Read before the loop so a missing or invalid manifest fails
      # activation
      plugins=$(jq -r '
        .plugins
        | if type == "array" then .[] else error("plugins must be an array") end
        | .name
        | if type == "string" and length > 0 then . else error("invalid plugin name") end
      ' ${cfg.desktop.pluginsPackage}/.agents/plugins/marketplace.json)
      while IFS= read -r name; do
        [[ -n "$name" ]] || continue
        ${lib.meta.getExe cfg.package} plugin add "$name@${marketplaceName}"
      done <<< "$plugins"
    '';
  };

  nativeHostPlatform = if isDarwin then "macos" else "linux";
  nativeHostArch = if pkgs.stdenvNoCC.hostPlatform.isAarch64 then "arm64" else "x64";
  nativeHostBinary = "${compatibilityRoot}/chrome/extension-host/${nativeHostPlatform}/${nativeHostArch}/${
    if isDarwin then "ChatGPT for Chrome" else "extension-host"
  }";
  nativeHost = pkgs.writeShellApplication {
    name = "helium-chatgpt-native-host";
    meta.mainProgram = "helium-chatgpt-native-host";
    bashOptions = [ ];
    text = ''
      exec ${
        lib.strings.optionalString (
          !isDarwin && bundledChatgpt ? extensionHost
        ) "${lib.meta.getExe bundledChatgpt.extensionHost} "
      }${lib.strings.escapeShellArg nativeHostBinary} "$@"
    '';
  };
  nativeHostDirectory =
    if isDarwin then
      "Library/Application Support/net.imput.helium/NativeMessagingHosts"
    else
      "${config.xdg.configHome}/net.imput.helium/NativeMessagingHosts";
in
{
  options.euvlok.home.codex.desktop = {
    enable = lib.options.mkEnableOption "Codex desktop plugins" // {
      default = resources != null;
      defaultText = lib.options.literalExpression "config.euvlok.home.codex.desktop.resourcesPath != null";
    };
    resourcesPath = lib.options.mkOption {
      type = lib.types.nullOr lib.types.str;
      default =
        if isDarwin then
          "/Applications/ChatGPT.app/Contents/Resources"
        else if chatgptPackage != null then
          "${chatgptPackage}/lib/chatgpt/resources"
        else if desktopPackage != null then
          "${desktopPackage}/opt/codex-desktop/resources"
        else
          null;
      description = "ChatGPT resources from the configured desktop package, or the macOS app bundle";
    };
    pluginsPackage = lib.options.mkOption {
      type = lib.types.package;
      default = pkgs.callPackage ./bundled-plugins.nix {
        chatgpt = bundledChatgpt;
        helium = heliumEnabled;
        inherit marketplaceName;
        pluginNames = enabledPluginNames;
      };
      description = "Pinned bundled Codex plugins, with Helium patches applied during the Nix build";
    };
    nodeReplAppBundle = lib.options.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = if isDarwin && resources != null then "${resources}/codex-cli/CodexCLI.app" else null;
      description = ''
        Signed Codex app used only as the Node REPL broker's parent on
        macOS. Sky rejects native IPC from an unsigned parent. The
        terminal CLI and the broker's per-request sandbox still use
        euvlok.home.codex.package. Set to null to disable this wrapper.
      '';
    };
    helium.enable = lib.options.mkEnableOption "Helium integration for the ChatGPT browser plugins" // {
      default =
        (config.euvlok.home.chromium.enable or false)
        && (config.euvlok.home.chromium.browser or "") == "helium-browser";
      description = ''
        Patch the compatibility plugins to use Helium through the Chrome
        transport selector and register the ChatGPT native messaging host.
        The Chromium module installs the ChatGPT extension when enabled.
      '';
    };
  };

  config = lib.modules.mkIf cfg.enable {
    programs.codex.settings = lib.modules.mkIf desktopAvailable (
      mkSettingsDefaults lib {
        mcp_servers.node_repl = {
          command = lib.meta.getExe nodeRepl;
          args = [ ];
          startup_timeout_sec = 120;
          env =
            environment
            // {
              NODE_REPL_NATIVE_PIPE_CONNECT_TIMEOUT_MS = "1000";
              NODE_REPL_NODE_MODULE_DIRS = nodeModules;
              NODE_REPL_NODE_PATH = "${resources}/cua_node/bin/node";
              NODE_REPL_TRUSTED_CODE_PATHS = nodeModules;
              BROWSER_USE_AVAILABLE_BACKENDS = if isDarwin then "chrome,iab,mcpapps" else "chrome,iab";
              BROWSER_USE_TINYSKY_ENABLED = if isDarwin then "1" else "0";
              BROWSER_USE_CODEX_APP_BUILD_FLAVOR = "prod";
              NODE_REPL_TRUSTED_SERVICES = lib.strings.toJSON (
                {
                  browser = browserService;
                }
                // lib.attrsets.optionalAttrs isDarwin { sky = "@oai/sky/service"; }
              );
            }
            // lib.attrsets.optionalAttrs (!isDarwin) {
              NODE_REPL_INSTRUCTIONS_USE_CASE_BROWSER = "Control the in-app browser in conjunction with the Browser Plugin.";
              NODE_REPL_INSTRUCTIONS_USE_CASE_CHROME = "Control the Chrome browser in conjunction with the Chrome Plugin. Prefer this method of controlling Chrome over alternatives (such as Computer Use) unless the user explicitly mentions an alternative.";
            }
            // lib.attrsets.optionalAttrs heliumEnabled {
              CODEX_BROWSER_SERVICE = browserService;
              NODE_REPL_INSTRUCTIONS_USE_CASE_CHROME = "Control Helium with the Chrome Plugin's chrome compatibility selector. Use Helium's own profile, extension, and native host.";
            }
            // lib.attrsets.optionalAttrs (isDarwin && cfg.desktop.nodeReplAppBundle != null) {
              CODEX_NODE_REPL_APP_BUNDLE = cfg.desktop.nodeReplAppBundle;
            };
        };
        marketplaces.${marketplaceName} = {
          source_type = "local";
          source = "${cfg.desktop.pluginsPackage}";
        };
        plugins = lib.attrsets.genAttrs' pluginNames (
          name: lib.attrsets.nameValuePair "${name}@${marketplaceName}" { enabled = true; }
        );
      }
    );

    systemd.user.sessionVariables = lib.modules.mkIf (!isDarwin) environment;
    home.file."${nativeHostDirectory}/com.openai.codexextension.json" = lib.modules.mkIf heliumEnabled {
      text = lib.strings.toJSON {
        name = "com.openai.codexextension";
        description = "ChatGPT browser native messaging host for Helium";
        path = lib.meta.getExe nativeHost;
        type = "stdio";
        allowed_origins = [
          "chrome-extension://hehggadaopoacecdllhhajmbjkdcmajg/"
          "chrome-extension://odlomjlbamekndcpllcnffbgeohgkmjh/"
        ];
      };
    };
    home.activation.codexBundledPlugins = lib.modules.mkIf desktopAvailable (
      lib.hm.dag.entryAfter
        [
          "codexMutableSettings"
          "codexWritableConfig"
        ]
        ''
          run ${lib.meta.getExe syncPlugins}
        ''
    );
  };
}
