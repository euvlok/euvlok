{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
  nix-update-script,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "millennium-extendium";
  version = "2.0.5";

  src = fetchurl {
    url = "https://github.com/BossSloth/Extendium/releases/download/v${finalAttrs.version}/extendium-${finalAttrs.version}.zip";
    hash = "sha256-B+ORfov4zWJKXmuNHEhWdquIrvnMJ+7dPd9Sky0hLzY=";
  };

  nativeBuildInputs = [ unzip ];
  sourceRoot = "extendium";

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/millennium/plugins/extendium"
    cp -r . "$out/share/millennium/plugins/extendium"
    runHook postInstall
  '';

  passthru = {
    millenniumPlugin = {
      name = "extendium";
      format = "directory";
      writable = true;
    };
    updateScript = nix-update-script {
      attrPath = finalAttrs.pname;
      extraArgs = [
        "--flake"
        "--format"
      ];
    };
  };

  meta = {
    description = "Chrome extension support for the Steam desktop client via Millennium";
    homepage = "https://redirect.github.com/BossSloth/Extendium";
    changelog = "https://redirect.github.com/BossSloth/Extendium/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.mit;
    platforms = lib.platforms.all;
  };
})
