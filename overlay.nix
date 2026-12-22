{
  inputs,
  hostPlatform ? null,
  buildPlatform ? hostPlatform,
  unstableSource ? inputs.nixpkgs,
  localPackagesOverlay ? inputs.self.overlays.packages,
}:
let
  inherit (inputs.nixpkgs) lib;

  stableConfigKeys = lib.attrsets.genAttrs [
    "allowUnfree"
    "allowUnfreePredicate"
    "allowUnfreePackages"
    "allowInsecurePredicate"
    "permittedInsecurePackages"
    "allowBroken"
    "allowUnsupportedSystem"
    "cudaSupport"
    "cudaCapabilities"
    "cudaForwardCompat"
    "rocmSupport"
  ] (_: null);

  /**
    Add an independent stable package set with the parent's platform and
    selected policy and GPU settings, without inheriting unstable defaults

    # Inputs

    `final`
    : Unused final package set

    `prev`
    : Parent package set supplying platforms and configuration

    # Type

    ```
    stableOverlay :: Pkgs -> Pkgs -> { stable :: Pkgs; }
    ```

    # Examples
    :::{.example}
    ## Select a stable package

    ```nix
    (stableOverlay final prev).stable.black
    => the Black package from the stable pin
    ```

    :::
  */
  stableOverlay = _final: prev: {
    stable = import inputs.nixpkgs-stable (
      packageSetArgs prev
      // {
        # Share host policy and GPU settings without unstable's option defaults
        config = lib.attrsets.intersectAttrs stableConfigKeys (prev.config or { });
      }
    );
  };

  /**
    Apply version-gated upstream fixes and keep heavy aarch64-linux C++ stacks
    on the cached Nixpkgs package set

    # Inputs

    `final`
    : Final package set, including the `stable` layer and any overrides

    `prev`
    : Package set before these fixes

    # Type

    ```
    packageFixesOverlay :: Pkgs -> Pkgs -> AttrSet
    ```

    # Examples
    :::{.example}
    ## Pass sigtool codesign to Darwin LLDB 23

    ```nix
    (packageFixesOverlay final prev).llvmPackages_latest.lldb
    => prev.llvmPackages_latest.lldb with CMAKE_CODESIGN set on Darwin
    ```

    :::
  */
  packageFixesOverlay =
    final: prev:
    lib.attrsets.optionalAttrs (prev.stdenv.hostPlatform.isLinux && prev.stdenv.hostPlatform.isAarch64)
      {
        # Keep Meta's C++ stack on cache.nixos.org's 64 KiB-page jemalloc build
        # instead of rebuilding it under nixos-raspberrypi's 16 KiB-page overlay
        inherit (final.stable)
          folly
          fizz
          wangle
          fbthrift
          fb303
          edencommon
          watchman
          ;
      }
    // lib.attrsets.optionalAttrs prev.stdenv.hostPlatform.isLinux {
      # Antigravity Hub 2.42.0 renamed the Linux binary from `antigravity` to
      # `antigravity-app`; update Nixpkgs postFixup wrapper until upstream catches up
      antigravity-hub = prev.antigravity-hub.overrideAttrs (
        finalAttrs: old: {
          postFixup =
            if
              lib.strings.versionAtLeast finalAttrs.version "2.42.0"
              && lib.strings.hasInfix "$out/share/antigravity/antigravity " (old.postFixup or "")
            then
              lib.strings.replaceString "$out/share/antigravity/antigravity "
                "$out/share/antigravity/antigravity-app "
                old.postFixup
            else
              old.postFixup;
        }
      );
      kdePackages = prev.kdePackages.overrideScope (
        _kfinal: kprev: {
          # Backport upstream KRDP 6.8/master pointer & HiDPI fixes until nixpkgs
          # moves past krdp 6.8.4:
          # - !277 (7502892f): map pointer to streamed output in --plasma mode
          # - !308 (92bcb15d): drop macOS Windows App duplicate pointer moves
          # - !313 (67bc8f72): inclusive TS_MONITOR_DEF bounds (fixes 1px blur)
          krdp =
            if kprev.krdp.version == "6.8.4" then
              kprev.krdp.overrideAttrs (old: {
                patches = (old.patches or [ ]) ++ [
                  (prev.fetchurl {
                    url = "https://invent.kde.org/plasma/krdp/-/commit/7502892f51bde9a3821634ef19f542c549df8fc3.patch";
                    hash = "sha256-hagvdmAd/1PrLmKZBMY7Zxnj8Gza3tIOuoctKNePM30=";
                  })
                  (prev.fetchurl {
                    url = "https://invent.kde.org/plasma/krdp/-/commit/92bcb15d7bf76122daa19bdfed5d8ad777281322.patch";
                    hash = "sha256-6ox27mR+naVatDGwQEOYZ0K+9pkXP4NFiILHCts3R2Q=";
                  })
                  (prev.fetchurl {
                    url = "https://invent.kde.org/plasma/krdp/-/commit/67bc8f72b9a8f85da3b018af1ed32681cf0beb0e.patch";
                    hash = "sha256-hkMZy2DTqiyLcM1pS4BfLZY/+GIjqExcO5cIh7OwNI4=";
                  })
                ];
              })
            else
              kprev.krdp;
        }
      );
    }
    // lib.attrsets.optionalAttrs prev.stdenv.hostPlatform.isDarwin {
      llvmPackages_latest =
        let
          llvm = prev.llvmPackages_latest;
        in
        if lib.versions.major llvm.lldb.version == "23" then
          llvm
          // {
            lldb = llvm.lldb.overrideAttrs (old: {
              # https://redirect.github.com/NixOS/nixpkgs/pull/567008
              # xcrun cannot discover codesign inside the Darwin build sandbox
              cmakeFlags = (old.cmakeFlags or [ ]) ++ [
                (lib.strings.cmakeFeature "CMAKE_CODESIGN" (
                  lib.meta.getExe' prev.buildPackages.darwin.sigtool "codesign"
                ))
              ];
            });
          }
        else
          llvm;
    }
    // {
      # Emergency bump for the 2026-12-17 PHP security releases (12 advisories,
      # including CVE-2026-150691, CVE-2026-150739, and CVE-2026-151070) until
      # nixpkgs-unstable packages PHP >= 8.4.29 and >= 8.5.14
      php84 =
        if lib.strings.versionOlder prev.php84.version "8.4.29" then
          prev.php84.override {
            version = "8.4.29";
            hash = "sha256-eJUQUG+RV7Z8hIyfFnTXL8/LNK7egOGGYNM2aeTa+fc=";
          }
        else
          prev.php84;
      php85 =
        if lib.strings.versionOlder prev.php85.version "8.5.14" then
          prev.php85.override {
            version = "8.5.14";
            hash = "sha256-WUYwOQMRtaVBTBCXYpDBx8zInf1lJ+qMqSh7ZkMJPFU=";
          }
        else
          prev.php85;
    };

  /**
    Select the local and optional cross platform for a secondary Nixpkgs
    import without inheriting the parent's elaborated platform records

    # Inputs

    `prev`
    : Parent package set supplying fallback build and host platforms

    # Type

    ```
    packageSetArgs :: Pkgs -> AttrSet
    ```

    # Examples
    :::{.example}
    ## Omit `crossSystem` on a native platform

    ```nix
    # With no platform overrides and a native x86_64 Linux package set
    packageSetArgs prev
    => { localSystem = "x86_64-linux"; }
    ```

    :::
  */
  packageSetArgs =
    prev:
    let
      # Keep secondary imports independent of the parent's elaborated platforms
      localSystem = lib.trivial.defaultTo prev.stdenvNoCC.buildPlatform.system buildPlatform;
      targetSystem = lib.trivial.defaultTo prev.stdenvNoCC.hostPlatform.system hostPlatform;
      isNative = lib.systems.equals (lib.systems.elaborate localSystem) (
        lib.systems.elaborate targetSystem
      );
    in
    {
      inherit localSystem;
    }
    # An explicit native crossSystem survives Nixpkgs' i686 re-import and turns
    # it back into x86_64, making multilib packages recurse into themselves
    // lib.attrsets.optionalAttrs (!isNative) { crossSystem = targetSystem; };

  /**
    Add an unstable package set using the parent's platforms and policy, then
    apply package fixes inside that package set

    # Inputs

    `final`
    : Unused final package set

    `prev`
    : Parent package set supplying the fallback platforms and configuration

    # Type

    ```
    unstableOverlay :: Pkgs -> Pkgs -> { unstable :: Pkgs; }
    ```

    # Examples
    :::{.example}
    ## Access a package from unstable

    ```nix
    (unstableOverlay final prev).unstable.hello
    => the hello package from `unstableSource`
    ```

    :::
  */
  unstableOverlay = _final: prev: {
    unstable = import unstableSource (
      packageSetArgs prev
      // {
        config = prev.config or { };
        overlays = [
          stableOverlay
          packageFixesOverlay
        ];
      }
    );
  };

  /**
    Expose eupkgs over unstable without rebuilding the Nixpkgs fixed point

    # Inputs

    `final`
    : Final package set, with an `unstable` layer to extend

    `prev`
    : Unused previous package set

    # Type

    ```
    eupkgsOverlay :: Pkgs -> Pkgs -> { eupkgs :: Pkgs; }
    ```

    # Examples
    :::{.example}
    ## Access a package carried through from unstable

    ```nix
    (eupkgsOverlay final prev).eupkgs.stdenv
    => final.unstable.stdenv
    ```

    :::
  */
  eupkgsOverlay =
    final: _prev:
    let
      base = final.unstable;
      additions = inputs.eupkgs.overlays.default scoped base;
      scoped = base // additions // { callPackage = base.newScope additions; };
    in
    {
      eupkgs = scoped;
    };
in
lib.fixedPoints.composeManyExtensions [
  # Establish the independent package sets before overlays that inspect or
  # extend the final package set. This keeps stdenv evaluation acyclic on
  # custom platform bootstraps such as nixos-raspberrypi
  stableOverlay
  unstableOverlay
  eupkgsOverlay
  packageFixesOverlay
  localPackagesOverlay
]
