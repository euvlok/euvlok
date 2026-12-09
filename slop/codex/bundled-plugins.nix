/**
  Select bundled Codex plugins and optionally adapt browser plugins for Helium

  # Inputs

  `args` (attribute set)
  : `lib` (required)
    : Nixpkgs library

    `stdenvNoCC`, `fetchurl`, `unzip`, `jq`, `moreutils` (required)
    : Nixpkgs build dependencies

    `chatgpt` (required)
    : Desktop derivation exposing `unwrapped` on Linux, unused on Darwin

    `helium` (optional, default: `false`)
    : Enable Helium compatibility patches for the selected browser plugins

    `marketplaceName` (required)
    : String replacing the bundled marketplace name

    `pluginNames` (required)
    : List of bundled plugin names to retain

  # Type
  ```
  bundledPlugins :: AttrSet -> Derivation
  ```

  # Examples
  :::{.example}
  ## `bundledPlugins` usage example
  ```nix
  pkgs.callPackage ./bundled-plugins.nix {
    inherit chatgpt;
    marketplaceName = "local";
    pluginNames = [ "browser" ];
  }
  => derivation containing the browser plugin in marketplace "local"
  ```
  :::
*/
{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
  jq,
  moreutils,
  chatgpt,
  helium ? false,
  marketplaceName,
  pluginNames,
}:
let
  isDarwin = stdenvNoCC.hostPlatform.isDarwin;
  darwinVersion = "26.1204.51411";
  darwinSources = {
    aarch64-darwin = {
      arch = "arm64";
      hash = "sha256-nkG3YsebS7VGPlvHt1zOMAmTlMtET0G+jBuYpEeALw4=";
    };
    x86_64-darwin = {
      arch = "x64";
      hash = "sha256-GZxN5CSTIzJpih1I5qJTazIxGhGBXxFCCFfC8ETEAzc=";
    };
  };
  darwinSource = darwinSources.${stdenvNoCC.hostPlatform.system};
  linux = {
    installations = [
      {
        commands = [
          "helium"
          "helium-browser"
        ];
        userDataDirName = "net.imput.helium";
      }
    ];
    nativeMessagingManifestDirectories = [ ".config/net.imput.helium/NativeMessagingHosts" ];
    configHomeEnvironmentVariables = [ "XDG_CONFIG_HOME" ];
    processNames = [
      "helium"
      "helium-browser"
    ];
    userDataDirectorySegments = [
      ".config"
      "net.imput.helium"
    ];
  };
  macos = {
    applicationNames = [ "Helium.app" ];
    bundleId = "net.imput.helium";
    nativeMessagingManifestDirectories = [
      "Library/Application Support/net.imput.helium/NativeMessagingHosts"
    ];
    processNames = [
      "Helium"
      "Helium Helper"
    ];
    userDataDirectorySegments = [
      "Library"
      "Application Support"
      "net.imput.helium"
    ];
  };
  heliumBrowser = lib.strings.toJSON {
    displayName = "Helium";
    shortDisplayName = "Helium";
    inherit linux macos;
  };
  bundledPluginNames = lib.lists.unique (pluginNames ++ lib.lists.optional helium "browser");
  browserPlugins = lib.lists.intersectLists bundledPluginNames [
    "browser"
    "chrome"
  ];
  registryBoundary = ''}},edge:{backendCompatibilityKey:"chrome",displayName:"Microsoft Edge"'';
  heliumRegistryBoundary = ''},...${heliumBrowser}},edge:{backendCompatibilityKey:"chrome",displayName:"Microsoft Edge"'';
  guidance = ''
    # Browser

    This installation controls Helium. For an explicit Helium request,
    use `agent.browsers.get("chrome")` and read its full documentation.
    The `chrome` selector is Helium's extension transport compatibility key.
    Use Helium for diagnostics, launch paths, profiles, and extension setup.
  '';
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "codex-bundled-plugins";
  version = if isDarwin then darwinVersion else lib.strings.getVersion chatgpt;
  src =
    if isDarwin then
      fetchurl {
        url = "https://persistent.oaistatic.com/codex-app-prod/ChatGPT-darwin-${darwinSource.arch}-${finalAttrs.version}.zip";
        inherit (darwinSource) hash;
      }
    else
      "${chatgpt.unwrapped}/lib/chatgpt/resources/plugins/openai-bundled";
  nativeBuildInputs = [
    jq
    moreutils
  ]
  ++ lib.lists.optional isDarwin unzip;
  # Extract only the plugins; stdenv handles source permissions and hooks
  unpackCmd = lib.strings.optionalString isDarwin ''
    unzip -q "$curSrc" 'ChatGPT.app/Contents/Resources/plugins/openai-bundled/*'
  '';
  sourceRoot =
    if isDarwin then "ChatGPT.app/Contents/Resources/plugins/openai-bundled" else "openai-bundled";
  dontConfigure = true;
  dontBuild = true;
  # Preserve the bundled native hosts' signatures and ELF interpreters
  dontFixup = true;
  postPatch = ''
    ${lib.strings.toShellVars {
      inherit marketplaceName;
      selectedPlugins = lib.strings.toJSON pluginNames;
    }}
    jq --arg name "$marketplaceName" \
      --argjson selected "$selectedPlugins" \
      '.name = $name | .plugins |= map(select(.name as $name | $selected | index($name)))' \
      .agents/plugins/marketplace.json | sponge .agents/plugins/marketplace.json
  ''
  + lib.strings.optionalString helium ''
    ${lib.strings.toShellVars {
      inherit
        browserPlugins
        heliumBrowser
        registryBoundary
        heliumRegistryBoundary
        guidance
        ;
    }}
    for name in "''${browserPlugins[@]}"; do
      plugin="plugins/$name"
      [[ -d "$plugin" ]] || continue
      # Override platform settings while preserving Chrome's transport fields
      for script in "$plugin"/scripts/*.mjs; do
        if grep -Fq 'backendCompatibilityKey:"chrome",displayName:"Google Chrome"' "$script"; then
          substituteInPlace "$script" \
            --replace-fail "$registryBoundary" "$heliumRegistryBoundary"
        fi
      done
      grep -Fq "$heliumRegistryBoundary" "$plugin/scripts/browser-client.mjs"
      diagnostics="$plugin/scripts/extension-ids.json"
      if [[ -f "$diagnostics" ]]; then
        jq --argjson browser "$heliumBrowser" \
          '(.browserDiagnostics[] | select(.browserFamily == "chrome")) |=
           (. += $browser | .linux |= (.commands = .installations[0].commands | del(.installations)))' \
          "$diagnostics" | sponge "$diagnostics"
      fi
      skill="$plugin/skills/control-chrome/SKILL.md"
      if [[ -f "$skill" ]]; then
        substituteInPlace "$skill" \
          --replace-quiet 'Google Chrome' 'Helium' \
          --replace-fail 'Chrome' 'Helium' \
          --replace-fail '# Browser' "$guidance"
        metadata="$plugin/.codex-plugin/plugin.json"
        jq '.interface |= (.displayName = "Helium" |
            .shortDescription |= (if type == "string" then gsub("Chrome"; "Helium") else . end) |
            .longDescription |= (if type == "string" then gsub("Chrome"; "Helium") else . end))' \
          "$metadata" | sponge "$metadata"
      fi
    done
    grep -Fq "$heliumRegistryBoundary" plugins/browser/scripts/browser-service.mjs
  '';
  installPhase = ''
    runHook preInstall
    ${lib.strings.toShellVar "bundledPluginNames" bundledPluginNames}
    mkdir -p "$out/plugins" "$out/.agents/plugins"
    for name in "''${bundledPluginNames[@]}"; do
      if [[ -d "plugins/$name" ]]; then
        cp -a "plugins/$name" "$out/plugins/"
      fi
    done
    cp .agents/plugins/marketplace.json "$out/.agents/plugins/"
    runHook postInstall
  '';
  meta = {
    description = "ChatGPT's bundled Codex marketplace with optional Helium patches";
    license = lib.licenses.unfree;
    platforms = lib.systems.doubles.linux ++ lib.systems.doubles.darwin;
  };
})
