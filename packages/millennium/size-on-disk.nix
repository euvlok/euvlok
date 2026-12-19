{
  lib,
  stdenvNoCC,
  fetchurl,
  nix-update-script,
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "millennium-size-on-disk";
  version = "1.4.1";

  src = fetchurl {
    url = "https://github.com/k0d13/steam-size-on-disk/releases/download/v${finalAttrs.version}/size-on-disk-${finalAttrs.version}.star";
    hash = "sha256-35jlUB+FdeRrXLF32UnjISi3JQl/gcuMtRydiIeOPuA=";
  };

  dontUnpack = true;
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall
    install -Dm644 "$src" "$out/share/millennium/plugins/size-on-disk.star"
    runHook postInstall
  '';

  passthru = {
    millenniumPlugin = {
      name = "size-on-disk";
      format = "star";
      writable = false;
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
    description = "Millennium plugin that displays a game's size on disk in Steam";
    homepage = "https://redirect.github.com/k0d13/steam-size-on-disk";
    changelog = "https://redirect.github.com/k0d13/steam-size-on-disk/releases/tag/v${finalAttrs.version}";
    license = lib.licenses.unfree;
    platforms = lib.platforms.all;
  };
})
