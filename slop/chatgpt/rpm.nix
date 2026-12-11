{
  lib,
  stdenvNoCC,
  fetchurl,
  rpmextract,
}:

let
  sources = {
    x86_64-linux = {
      arch = "x86_64";
      hash = "sha256-EgwjxA2R/Nk2TGrz8E2Gk8HPYwd+vdx/IuQCkZM1mU8=";
    };
    aarch64-linux = {
      arch = "aarch64";
      hash = "sha256-QvIO6jx1nWamBnnfZ12FeTUfc7mE+pOswCxylzAj1OQ=";
    };
  };
  /**
    Fetch the pinned RPM for one of the supported ChatGPT Linux systems

    # Inputs

    `version`
    : Upstream dotted release version matching the pinned hashes

    `system`
    : `x86_64-linux` or `aarch64-linux`

    # Type
    ```
    fetchSource :: String -> String -> Derivation
    ```

    # Examples
    :::{.example}
    ## `fetchSource` usage example
    ```nix
    (fetchSource version "aarch64-linux").name
    => "chatgpt-${version}-1.aarch64.rpm"
    ```
    :::
  */
  fetchSource =
    version: system:
    let
      source = sources.${system};
    in
    fetchurl {
      url = "https://persistent.oaistatic.com/codex-app-prod/linux/rpm/${source.arch}/chatgpt-${version}-1.${source.arch}.rpm";
      inherit (source) hash;
    };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "chatgpt-unwrapped";
  version = "26.1204.51411";
  src = fetchSource finalAttrs.version stdenvNoCC.hostPlatform.system;
  nativeBuildInputs = [ rpmextract ];
  sourceRoot = ".";
  unpackPhase = ''
    runHook preUnpack
    rpmextract "$src"
    runHook postUnpack
  '';
  dontBuild = true;
  # Keep the vendor's ELF interpreters, resources, and native modules
  # together; the FHS environment supplies their runtime dependencies
  dontFixup = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out"
    cp -a usr/bin usr/lib usr/share "$out/"
    runHook postInstall
  '';
  meta = {
    license = lib.licenses.unfree;
    platforms = lib.attrsets.attrNames sources;
  };
  # Refresh both RPM hashes with native fetchers, including unchanged
  # versions, without requiring a builder for the other architecture
  passthru.updateSources = lib.attrsets.mapAttrs (
    system: _:
    finalAttrs.finalPackage.overrideAttrs (
      variant: _: {
        src = fetchSource variant.version system;
      }
    )
  ) sources;
})
