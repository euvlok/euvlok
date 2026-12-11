{
  autoPatchelfHook,
  fetchurl,
  intellij-idea,
  lib,
  stdenv,
  unzip,
}:
let
  inherit (stdenv.hostPlatform) system;
  platforms = {
    aarch64-darwin = {
      suffix = "mac-arm64";
      rust = {
        release = "22407/1234192";
        hash = "sha256-NEK8D9EiT7CyHcdx+WGB3NuLPNeDCqlFPWvhbFKGgDE=";
      };
      nativeDebug = {
        release = "12775/1231870";
        hash = "sha256-YKDiZsfrHo19yRvblOEmVFTNZsmyd0Tt8Kumr0DMjfI=";
      };
    };
    aarch64-linux = {
      suffix = "linux-arm64";
      rust = {
        release = "22407/1234188";
        hash = "sha256-4piQhRUH4PLMRzQPoWHj0VfI1PkD1Fur7+QDSszvq9M=";
      };
      nativeDebug = {
        release = "12775/1231883";
        hash = "sha256-PUc3/EjqDdLiLTKfcEIyyGqaPtfEzY5FflzZtrVlIQk=";
      };
    };
    x86_64-linux = {
      suffix = "linux-x86_64";
      rust = {
        release = "22407/1234191";
        hash = "sha256-AQNzAVgQBaXwTm5Wv2II2xss/O8KEFit+MtlEi2SmJk=";
      };
      nativeDebug = {
        release = "12775/1231902";
        hash = "sha256-OHnebD/kzo/aaR1y4lrE1MXeB2Pl1SGZLtyiZVvGez8=";
      };
    };
  };
  platform = platforms.${system};

  # The catalog lacks EmmyLua2 for IDEA 263 and omits the platform-specific
  # Rust and Native Debugging archives. Pin the compatible Marketplace builds
  plugins = {
    IntelliJ-EmmyLua2 = {
      version = "0.25.1.124-IDEA262";
      release = "25076/1224852";
      hash = "sha256-bZzmmpdeNKQP+TpovkT70RA2e16bK51xVvWK4s+mx88=";
      postPatch = ''
        chmod +x server/*/emmylua_ls
      '';
    };
    intellij-rust = platform.rust // {
      version = "263.8311.220-${platform.suffix}";
    };
    nativeDebug-plugin = platform.nativeDebug // {
      version = "263.8311.190-${platform.suffix}";
      # The Rust debugger toolchain supplies liblldb separately
      runtimeProvidedLibraries = [ "liblldb.so" ];
    };
  };
in
assert lib.asserts.assertMsg (
  lib.versions.major intellij-idea.buildNumber == "263"
  && lib.strings.versionAtLeast intellij-idea.buildNumber "263.8311"
) "The pinned plugins require IntelliJ IDEA 263.8311 or later within build series 263";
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
