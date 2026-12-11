{
  autoPatchelfHook,
  euvlokData,
  fetchurl,
  intellij-idea,
  lib,
  stdenv,
  unzip,
}:
let
  inherit (stdenv.hostPlatform) system;
  pins = lib.trivial.importTOML (euvlokData + "/jetbrains/idea.toml");
  platform = pins.platforms.${system};

  # The catalog lacks EmmyLua2 for IDEA 263 and omits the platform-specific
  # Rust and Native Debugging archives. Pin the compatible Marketplace builds
  plugins = {
    IntelliJ-EmmyLua2 = pins.emmyLua // {
      postPatch = ''
        chmod +x server/*/emmylua_ls
      '';
    };
    intellij-rust = platform.rust // {
      version = "${pins.rustVersion}-${platform.suffix}";
    };
    nativeDebug-plugin = platform.nativeDebug // {
      version = "${pins.nativeDebugVersion}-${platform.suffix}";
      # The Rust debugger toolchain supplies liblldb separately
      runtimeProvidedLibraries = [ "liblldb.so" ];
    };
  };
in
assert lib.asserts.assertMsg (
  lib.versions.major intellij-idea.buildNumber == lib.versions.major pins.minimumBuild
  && lib.strings.versionAtLeast intellij-idea.buildNumber pins.minimumBuild
) "The pinned plugins require IntelliJ IDEA ${pins.minimumBuild} or later within its build series";
lib.attrsets.mapAttrsToList (
  pname: plugin:
  stdenv.mkDerivation (finalAttrs: {
    inherit pname;
    inherit (plugin) version;
    src = fetchurl {
      url = "https://downloads.marketplace.jetbrains.com/files/${plugin.release}/${pname}-${finalAttrs.version}.zip";
      inherit (plugin) hash;
    };
    nativeBuildInputs = [ unzip ] ++ lib.lists.optional stdenv.hostPlatform.isLinux autoPatchelfHook;
    buildInputs = lib.lists.optional stdenv.hostPlatform.isLinux (lib.attrsets.getLib stdenv.cc.cc);
    autoPatchelfIgnoreMissingDeps = plugin.runtimeProvidedLibraries or [ ];
    postPatch = plugin.postPatch or "";
    dontBuild = true;
    dontStrip = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -r . "$out"
      runHook postInstall
    '';
  })
) plugins
