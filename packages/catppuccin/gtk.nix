{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  bash,
  nix-update-script,
  sassc,
  flavor ? "mocha",
  accent ? "mauve",
  size ? "standard",
  rimless ? false,
}:
let
  pname = "catppuccin-gtk-fausto";
  color = if flavor == "latte" then "Light" else "Dark";
  base =
    if flavor == "frappe" then
      "-Frappe"
    else if flavor == "macchiato" then
      "-Macchiato"
    else
      "";
  tweaks = lib.lists.optionals (base != "") [ flavor ] ++ lib.lists.optional rimless "rimless";
  themeName =
    "Catppuccin${base}-${lib.strings.toSentenceCase accent}-${color}"
    + lib.strings.optionalString (size == "compact") "-Compact"
    + lib.strings.optionalString rimless "-R";
in
lib.trivial.checkListOfEnum "${pname}: flavor"
  [
    "latte"
    "frappe"
    "macchiato"
    "mocha"
  ]
  [ flavor ]
  lib.trivial.checkListOfEnum
  "${pname}: accent"
  [
    "blue"
    "flamingo"
    "green"
    "lavender"
    "maroon"
    "mauve"
    "peach"
    "pink"
    "red"
    "rosewater"
    "sapphire"
    "sky"
    "teal"
    "yellow"
  ]
  [ accent ]
  lib.trivial.checkListOfEnum
  "${pname}: size"
  [
    "standard"
    "compact"
  ]
  [ size ]
  stdenvNoCC.mkDerivation
  (finalAttrs: {
    inherit pname;
    version = "unstable-2026-06-25";

    src = fetchFromGitHub {
      owner = "Fausto-Korpsvart";
      repo = "Catppuccin-GTK-Theme";
      rev = "a0f69cc33299dc97267c3507fe8a001aecc46b0f";
      hash = "sha256-bSEWm62EWHC9zcYA+YoQp2cuSFt2FDsjalapnjYdoYU=";
    };

    patches = [
      ../patches/catppuccin/gtk/accent.patch
      ../patches/catppuccin/gtk/rimless.patch
    ];

    nativeBuildInputs = [
      bash
      sassc
    ];
    dontConfigure = true;
    dontBuild = true;

    installPhase = ''
      runHook preInstall
      cd themes
      HOME="$TMPDIR" BATCH_MODE=true bash ./install.sh \
        --dest "$out/share/themes" \
        --accent ${accent} \
        --mode ${lib.strings.toLower color} \
        --size ${size} \
        ${lib.strings.optionalString (tweaks != [ ]) "--tweaks ${lib.strings.escapeShellArgs tweaks}"}
      runHook postInstall
    '';

    passthru = {
      inherit themeName;
      # Refresh hashes even when two Renovate revisions share a commit date
      updateSource = finalAttrs.finalPackage;
      updateScript = nix-update-script {
        attrPath = "catppuccin-gtk";
        extraArgs = [
          "--flake"
          "--format"
          "--version=branch"
          "--version-regex=.*-(unstable-.*)"
          "--subpackage=updateSource"
        ];
      };
    };

    meta = {
      description = "Catppuccin GTK theme by Fausto-Korpsvart";
      homepage = "https://redirect.github.com/Fausto-Korpsvart/Catppuccin-GTK-Theme";
      license = lib.licenses.gpl3Only;
      platforms = lib.systems.doubles.linux;
    };
  })
