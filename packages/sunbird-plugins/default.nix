{
  lib,
  stdenvNoCC,
  fetchurl,
  diffutils,
  jq,
  coreutils,
  gh,
  git,
  gnutar,
  nix,
  writeShellApplication,
}:
let
  source = lib.trivial.importJSON ./sources.json;
  # The release's catalog entries, keyed by plugin name
  catalog = lib.attrsets.genAttrs' (lib.trivial.importJSON ./catalog.json) (
    entry: lib.attrsets.nameValuePair entry.name entry
  );
  artifacts = lib.attrsets.mapAttrs (name: entry: "${name}.${entry.format or "js"}") catalog;
  updater = writeShellApplication {
    name = "sunbird-plugins-update";
    runtimeInputs = [
      coreutils
      gh
      git
      gnutar
      jq
      nix
    ];
    text = ''
      cd "$(git rev-parse --show-toplevel)"
      version=$(nix eval --raw --impure --no-write-lock-file --expr '
        (builtins.getFlake ("git+file://" + toString ./.)).inputs.nixcord.packages.${stdenvNoCC.hostPlatform.system}.sunbird.version
      ')
      version="''${version%%-unstable-*}"
      directory=packages/sunbird-plugins
      if [[ $version == "$(jq -er .version "$directory/sources.json")" ]]; then
        exit 0
      fi

      release=$(gh api "repos/sunbird-tools/sunbird/releases/tags/v$version")
      asset=$(jq -er '
        .assets[] | select(.name == "site.tar.gz" and (.digest | startswith("sha256:")))
        | [.id, (.digest | ltrimstr("sha256:"))] | @tsv
      ' <<<"$release")
      IFS=$'\t' read -r asset_id digest <<<"$asset"
      temporary=$(mktemp -d "$directory/.update.XXXXXX")
      trap 'rm -rf -- "$temporary"' EXIT

      gh api -H 'Accept: application/octet-stream' \
        "repos/sunbird-tools/sunbird/releases/assets/$asset_id" > "$temporary/site.tar.gz"
      printf '%s  %s\n' "$digest" "$temporary/site.tar.gz" | sha256sum --check
      tar -xOf "$temporary/site.tar.gz" plugins/index.json > "$temporary/catalog.json"
      hash=$(nix hash convert --hash-algo sha256 --to sri "$digest")
      loader=$(tar -xOf "$temporary/site.tar.gz" version.json | jq -er .loader)
      jq -n --arg version "$version" --arg hash "$hash" --arg loader "$loader" \
        '{ version: $version, hash: $hash, loader: $loader }' > "$temporary/sources.json"
      mv -fT -- "$temporary/catalog.json" "$directory/catalog.json"
      mv -fT -- "$temporary/sources.json" "$directory/sources.json"
    '';
  };
in
stdenvNoCC.mkDerivation {
  pname = "sunbird-plugins";
  inherit (source) version;

  # The stable archive records the loader it was built for
  # Development builds have no version-specific archive
  src = fetchurl {
    url = "https://github.com/sunbird-tools/sunbird/releases/download/v${source.version}/site.tar.gz";
    inherit (source) hash;
    name = "sunbird-${source.version}-site.tar.gz";
  };

  nativeBuildInputs = [
    diffutils
    jq
  ];
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    # Check the metadata used by host evaluations against the archive
    cmp plugins/index.json ${./catalog.json}
    test "$(jq -er .loader version.json)" = ${lib.strings.escapeShellArg source.loader}
    mkdir -p "$out"
    for artifact in ${lib.strings.escapeShellArgs (lib.attrsets.attrValues artifacts)}; do
      cp "plugins/$artifact" "$out/"
    done

    runHook postInstall
  '';

  passthru = {
    inherit artifacts catalog;
    loaderVersion = source.loader;
    # Follows the Sunbird version locked through the nixcord input
    updateScript = lib.meta.getExe updater;
  };

  meta = {
    description = "Plugin bundles from a Sunbird release for Discord Phoenix";
    homepage = "https://sunbird.tools/";
    license = lib.licenses.eupl12;
    platforms = lib.systems.doubles.linux ++ lib.systems.doubles.darwin;
  };
}
