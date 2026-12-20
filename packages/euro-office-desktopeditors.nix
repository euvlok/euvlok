{
  lib,
  stdenv,
  stdenvNoCC,
  fetchurl,
  gst_all_1,
  undmg,
  upstream,
}:
let
  inherit (stdenvNoCC) hostPlatform;
  version = "9.3.10";
  armLinux = hostPlatform.system == "aarch64-linux";
in
if hostPlatform.system == "aarch64-darwin" then
  upstream.override {
    # Replace the Linux FHS wrapper without evaluating its dependencies
    buildFHSEnv =
      upstreamAttrs:
      stdenvNoCC.mkDerivation (finalAttrs: {
        inherit (upstreamAttrs finalAttrs) pname;
        inherit version;

        src = fetchurl {
          url = "https://github.com/Euro-Office/DesktopEditors/releases/download/v${finalAttrs.version}/Euro-Office-DesktopEditors-${finalAttrs.version}-0-macos-arm64.dmg";
          hash = "sha256-PWU39/CCXyEGVBVsROOssTPlFV+ZaLk+jAqX/E8DX4g=";
        };

        nativeBuildInputs = [ undmg ];
        sourceRoot = ".";
        dontConfigure = true;
        dontBuild = true;
        dontFixup = true;

        installPhase = ''
          runHook preInstall
          mkdir -p "$out/Applications"
          mv Euro-Office.app "$out/Applications/"
          runHook postInstall
        '';

        meta = (lib.attrsets.removeAttrs (upstreamAttrs finalAttrs).meta [ "mainProgram" ]) // {
          platforms = [ "aarch64-darwin" ];
        };
      });
  }
else if armLinux || hostPlatform.system == "x86_64-linux" then
  # Keep the Debian packaging and FHS wrapper from Nixpkgs
  (upstream.override {
    stdenv = stdenv // {
      mkDerivation =
        args:
        (stdenv.mkDerivation args).overrideAttrs (
          finalAttrs: old: {
            inherit version;
            src = fetchurl {
              url = "https://github.com/Euro-Office/DesktopEditors/releases/download/v${finalAttrs.version}/euro-office-euro-office_${finalAttrs.version}-0_${
                if armLinux then "arm64" else "amd64"
              }.deb";
              hash =
                if armLinux then
                  "sha256-/0JdGwLk+2NOllAUM4Bs77BQmt8WbqRyzYTziefJFzU="
                else
                  "sha256-3DNddXnW1KAcK1Xpq7zxTimrSBCx+Fevjlekou5K6ys=";
            };
            # The ARM64 Qt media plugin links against GStreamer Bad libraries
            buildInputs = old.buildInputs ++ lib.optional armLinux gst_all_1.gst-plugins-bad;
          }
        );
    };
  }).overrideAttrs
    (old: {
      meta = old.meta // {
        platforms = old.meta.platforms ++ [ "aarch64-linux" ];
      };
    })
else
  upstream
