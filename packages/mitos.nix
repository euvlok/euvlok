{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  libgcc,
  installShellFiles,
  nix-update-script,
}:
let
  inherit (stdenvNoCC.hostPlatform) isLinux system;
  platforms = {
    aarch64-darwin = {
      target = "aarch64-macos";
      hash = "sha256-/8zGOBfmX1Lg5e9+NZKt84QR/TZcYAuBZYD42SsTEak=";
    };
    aarch64-linux = {
      target = "aarch64-linux";
      hash = "sha256-Tzm2IrDW7vWalehszoGjzTlulnlPcPJWrqy+qkfjpv0=";
    };
    x86_64-darwin = {
      target = "x86_64-macos";
      hash = "sha256-wFP/gFdZfKDVoBvJuPqIn7jI9sgGpozrfilPVBOdKXg=";
    };
    x86_64-linux = {
      target = "x86_64-linux";
      hash = "sha256-PFddQyl8vDmhnK2AV/D1d2hpmUa//dOWJZaSyLrcNhQ=";
    };
  };
in
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "mitos";
  version = "0.3.0";

  src = finalAttrs.passthru.releaseArchives.${system};

  nativeBuildInputs = [ installShellFiles ] ++ lib.lists.optional isLinux autoPatchelfHook;
  buildInputs = lib.lists.optionals isLinux [
    libgcc
    stdenv.cc.cc.lib
  ];

  dontBuild = true;
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    # MitOS finds runtime assets next to the resolved executable
    install -Dm755 ms "$out/libexec/mitos/ms"
    mv runtime "$out/libexec/mitos/runtime"
    mkdir -p "$out/bin"
    ln -s ../libexec/mitos/ms "$out/bin/ms"

    install -Dm644 LICENSE "$out/share/licenses/mitos/LICENSE"
    installShellCompletion --cmd ms \
      --bash contrib/completion/ms.bash \
      --fish contrib/completion/ms.fish \
      --zsh contrib/completion/ms.zsh

    runHook postInstall
  '';

  passthru = {
    releaseArchives = lib.attrsets.mapAttrs (
      _:
      { target, hash }:
      fetchurl {
        url = "https://github.com/mitos-editor/mitos/releases/download/v${finalAttrs.version}/mitos-v${finalAttrs.version}-${target}.tar.xz";
        inherit hash;
      }
    ) platforms;
    # Expose all archives to nix-update without requiring builders for other systems
    updateSources = lib.attrsets.mapAttrs (
      _: src: finalAttrs.finalPackage.overrideAttrs { inherit src; }
    ) finalAttrs.passthru.releaseArchives;
    updateScript = nix-update-script {
      attrPath = "mitos";
      extraArgs = [
        "--flake"
        "--override-filename=packages/mitos.nix"
      ]
      ++ lib.attrsets.mapAttrsToList (platform: _: "--subpackage=updateSources.${platform}") platforms;
    };
  };

  meta = {
    description = "Prebuilt selection-first modal text editor";
    homepage = "https://mitos.computer";
    changelog = "https://redirect.github.com/mitos-editor/mitos/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mpl20;
    mainProgram = "ms";
    platforms = lib.attrsets.attrNames platforms;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
