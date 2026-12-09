{
  lib,
  stdenv,
  fetchurl,
  wrapGAppsHook3,
  autoPatchelfHook,
  alsa-lib,
  curl,
  dbus-glib,
  gtk3,
  libxtst,
  libva,
  pciutils,
  pipewire,
  adwaita-icon-theme,
  patchelfUnstable,
  undmg,
  coreutils,
  gh,
  jq,
  writeShellApplication,
}:
let
  inherit (stdenv.hostPlatform) isDarwin system;
  repository = "Floorp-Projects/Floorp";
  release = lib.trivial.importJSON ./floorp-sources.json;
  artifacts = {
    aarch64-darwin = "floorp-macOS-universal.dmg";
    x86_64-darwin = "floorp-macOS-universal.dmg";
    aarch64-linux = "floorp-linux-aarch64.tar.xz";
    x86_64-linux = "floorp-linux-x86_64.tar.xz";
  };
  artifact = artifacts.${system};
  libName = "floorp";
in
stdenv.mkDerivation (finalAttrs: {
  pname = "floorp-bin-unwrapped";
  inherit (release) version;
  src = fetchurl {
    url = "https://github.com/${repository}/releases/download/v${finalAttrs.version}/${artifact}";
    sha256 = release.sha256.${artifact};
  };

  nativeBuildInputs =
    if isDarwin then
      [ undmg ]
    else
      [
        autoPatchelfHook
        patchelfUnstable
        wrapGAppsHook3
      ];
  buildInputs = lib.lists.optionals (!isDarwin) [
    adwaita-icon-theme
    alsa-lib
    dbus-glib
    gtk3
    libxtst
  ];
  runtimeDependencies = lib.lists.optionals (!isDarwin) [
    curl
    libva.out
    pciutils
  ];
  appendRunpaths = lib.lists.optional (!isDarwin) "${pipewire}/lib";
  patchelfFlags = [ "--no-clobber-old-sections" ];
  sourceRoot = lib.lists.optional isDarwin ".";
  dontBuild = true;
  dontConfigure = true;
  dontFixup = isDarwin;

  installPhase = ''
    runHook preInstall
  ''
  + (
    if isDarwin then
      ''
        mkdir -p "$out/Applications"
        mv Floorp.app "$out/Applications/"
      ''
    else
      ''
        mkdir -p "$out/lib/${libName}" "$out/bin"
        cp -a . "$out/lib/${libName}/"
        ln -s "../lib/${libName}/floorp" "$out/bin/floorp"
      ''
  )
  + ''
    runHook postInstall
  '';

  passthru = {
    applicationName = "Floorp";
    binaryName = "floorp";
    inherit gtk3 libName;
    withFFmpeg = true;
    withGSSAPI = true;
    updateScript = lib.meta.getExe (writeShellApplication {
      name = "floorp-update";
      runtimeInputs = [
        coreutils
        gh
        jq
      ];
      text = ''
        target=packages/floorp-sources.json
        temp=$(mktemp "$target.XXXXXX")
        trap 'rm -f -- "$temp"' EXIT
        gh api repos/${repository}/releases/latest | jq -e --argjson names ${lib.strings.escapeShellArg (builtins.toJSON (lib.lists.unique (lib.attrsets.attrValues artifacts)))} '
          (.assets | map({key: .name, value: .digest}) | from_entries) as $digests
          | if (.tag_name | test("^v[0-9]+(\\.[0-9]+)+$"))
            and all($names[]; ($digests[.] // "") | test("^sha256:[0-9a-f]{64}$"))
            then {version: .tag_name[1:], sha256: (
              $names | map({key: ., value: ($digests[.] | sub("^sha256:"; ""))}) | from_entries
            )}
            else error("missing Floorp release version or asset digest")
            end
        ' > "$temp"
        mv -- "$temp" "$target"
      '';
    });
  };

  meta = {
    description = "Firefox-based browser with additional customization options";
    homepage = "https://floorp.app/";
    license = [
      lib.licenses.mpl20
      lib.licenses.mit
    ];
    mainProgram = "floorp";
    platforms = lib.attrsets.attrNames artifacts;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
  };
})
