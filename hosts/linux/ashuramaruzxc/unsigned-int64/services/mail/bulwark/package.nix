{
  lib,
  buildNpmPackage,
  fetchFromGitHub,
  google-fonts,
  nodejs,
  stdenv,
  nix-update-script,
}:
buildNpmPackage (finalAttrs: {
  pname = "bulwark";
  version = "1.22.2";

  src = fetchFromGitHub {
    owner = "bulwarkmail";
    repo = "webmail";
    tag = finalAttrs.version;
    hash = "sha256-GKXlJ/rEy96kCj0RJ5N1GV/kdlxGPDKQiLy2JhWNKh4=";
  };

  npmDepsHash = "sha256-OEHTXSzaydDlZ0A6BzIa7wg9QS6QsI59+3e3gsF91QM=";

  strictDeps = true;

  # Avoid @sentry/cli binary download in sandbox
  env.SENTRYCLI_SKIP_DOWNLOAD = "1";

  patches = [ ./01-localfont.patch ];

  configurePhase = ''
    runHook preConfigure

    mkdir -p app/fonts
    cp "${
      google-fonts.override { fonts = [ "Geist" ]; }
    }/share/fonts/truetype/Geist[wght].ttf" app/fonts/Geist.ttf
    cp "${
      google-fonts.override { fonts = [ "GeistMono" ]; }
    }/share/fonts/truetype/GeistMono[wght].ttf" app/fonts/GeistMono.ttf
    cp "${
      google-fonts.override { fonts = [ "HankenGrotesk" ]; }
    }/share/fonts/truetype/HankenGrotesk[wght].ttf" app/fonts/HankenGrotesk.ttf

    runHook postConfigure
  '';

  buildPhase = ''
    runHook preBuild

    # Strip dev mock route and tests before type-checking
    rm -rf app/api/dev-jmap
    find . -path ./node_modules -prune -o \
      \( -name __tests__ -o -name "*.test.ts" -o -name "*.test.tsx" \) \
      -prune -exec rm -rf {} \;

    node scripts/build-pst-worker.mjs
    node scripts/build-store-worker.mjs
    node scripts/build-plugin-sandbox.mjs
    NEXT_TELEMETRY_DISABLED=1 \
      GIT_COMMIT=334051feb \
      NODE_OPTIONS="--max-old-space-size=4096" \
      node_modules/.bin/next build --webpack
    node scripts/standalone-guard.mjs

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    mkdir -p "$out"
    cp -R .next/standalone/. "$out/"
    cp -R public "$out/public"
    cp -R .next/static "$out/.next/static"

    makeWrapper ${lib.meta.getExe nodejs} "$out/bin/bulwark" \
      --add-flags "$out/server.js" \
      --set NODE_ENV production \
      --set NEXT_TELEMETRY_DISABLED 1

    runHook postInstall
  '';

  postInstall = ''
    rm -rf "$out"/node_modules/@img/*-${if stdenv.hostPlatform.isMusl then "linux" else "linuxmusl"}-*
  '';

  __structuredAttrs = true;

  passthru.updateScript = nix-update-script { };

  meta = {
    description = "Modern, self-hosted webmail client for Stalwart Mail Server";
    homepage = "https://bulwarkmail.org";
    changelog = "https://redirect.github.com/bulwarkmail/webmail/releases/tag/${finalAttrs.src.tag}";
    license = lib.licenses.agpl3Only;
    mainProgram = "bulwark";
  };
})
