{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  nix-update-script,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "catppuccin-konsole";
  version = "0-unstable-2026-11-15";

  src = fetchFromGitHub {
    owner = "catppuccin";
    repo = "konsole";
    rev = "a4e18c1c8bba6c283ed3b539100050c3d9a80bee";
    hash = "sha256-TR6eivKpBBzRJCZgFu6YdHtvfGMxl7m7+Ff5T7rcSPg=";
  };

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm644 themes/*.colorscheme -t "$out/share/konsole"
    runHook postInstall
  '';

  passthru.updateScript = nix-update-script {
    attrPath = finalAttrs.pname;
    extraArgs = [
      "--flake"
      "--format"
      "--version=branch"
    ];
  };

  meta = {
    description = "Soothing pastel theme for Konsole and Kwi";
    homepage = "https://redirect.github.com/catppuccin/konsole";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
