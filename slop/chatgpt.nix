{
  lib,
  stdenvNoCC,
  callPackage,
  path,
  fetchurl,
  rpmextract,
  buildFHSEnv,
  cacert,
  glib-networking,
  dconf,
  gdk-pixbuf,
  nix-update-script,
  writeShellApplication,
  curl,
  python315,
}:
let
  sources = {
    x86_64-linux = {
      arch = "x86_64";
      hash = "sha256-EgwjxA2R/Nk2TGrz8E2Gk8HPYwd+vdx/IuQCkZM1mU8=";
    };
    aarch64-linux = {
      arch = "aarch64";
      hash = "sha256-QvIO6jx1nWamBnnfZ12FeTUfc7mE+pOswCxylzAj1OQ=";
    };
  };

  /**
    Fetch the pinned RPM for one of the supported ChatGPT Linux systems

    # Inputs

    `version`
    : Upstream dotted release version matching the pinned hashes

    `system`
    : `x86_64-linux` or `aarch64-linux`

    # Type
    ```
    fetchSource :: String -> String -> Derivation
    ```

    # Examples
    :::{.example}
    ## `fetchSource` usage example
    ```nix
    (fetchSource version "aarch64-linux").name
    => "chatgpt-${version}-1.aarch64.rpm"
    ```
    :::
  */
  fetchSource =
    version: system:
    let
      source = sources.${system};
    in
    fetchurl {
      url = "https://persistent.oaistatic.com/codex-app-prod/linux/rpm/${source.arch}/chatgpt-${version}-1.${source.arch}.rpm";
      inherit (source) hash;
    };

  payload = stdenvNoCC.mkDerivation (finalAttrs: {
    pname = "chatgpt-unwrapped";
    version = "26.1204.51411";
    src = fetchSource finalAttrs.version stdenvNoCC.hostPlatform.system;
    nativeBuildInputs = [ rpmextract ];
    sourceRoot = ".";
    unpackPhase = ''
      runHook preUnpack
      rpmextract "$src"
      runHook postUnpack
    '';
    dontBuild = true;
    # Keep the vendor's ELF interpreters, resources, and native modules
    # together; the FHS environment supplies their runtime dependencies
    dontFixup = true;
    installPhase = ''
      runHook preInstall
      mkdir -p "$out"
      cp -a usr/bin usr/lib usr/share "$out/"
      runHook postInstall
    '';
    meta = {
      license = lib.licenses.unfree;
      platforms = lib.attrsets.attrNames sources;
    };
    # Refresh both RPM hashes with native fetchers, including unchanged
    # versions, without requiring a builder for the other architecture
    passthru.updateSources = lib.attrsets.mapAttrs (
      system: _:
      finalAttrs.finalPackage.overrideAttrs (
        variant: _: {
          src = fetchSource variant.version system;
        }
      )
    ) sources;
  });

  # Reuse Nixpkgs' synchronized writable plugin cache inside the FHS
  # environment without patching the vendor's binaries or resource tree
  pluginLauncher = callPackage (path + "/pkgs/by-name/ch/chatgpt/launcher.nix") { };

  fhsArgs = {
    inherit (payload) version;
    multiArch = false;
    # Detached windows and child services must survive their launcher
    dieWithParent = false;
    targetPkgs = pkgs: [
      payload
      # ChatGPT and its Chromium runtime, including dlopen dependencies
      pkgs.alsa-lib
      pkgs.at-spi2-core
      pkgs.cairo
      pkgs.cups
      pkgs.dbus
      pkgs.expat
      pkgs.fontconfig
      pkgs.freetype
      gdk-pixbuf
      pkgs.glib
      pkgs.gtk3
      pkgs.libcanberra-gtk3
      pkgs.libdrm
      pkgs.libgbm
      pkgs.libglvnd
      pkgs.libnotify
      pkgs.libpulseaudio
      pkgs.libsecret
      pkgs.libva
      pkgs.libxcb
      pkgs.libxkbcommon
      pkgs.nspr
      pkgs.nss
      pkgs.pango
      pkgs.pipewire
      pkgs.mesa
      pkgs.systemdLibs
      pkgs.vulkan-loader
      pkgs.wayland
      pkgs.libx11
      pkgs.libxcomposite
      pkgs.libxdamage
      pkgs.libxext
      pkgs.libxfixes
      pkgs.libxrandr

      # Chromium ships optional shims for both Qt desktop versions
      pkgs.qt5.qtbase
      pkgs.qt6.qtbase

      # USB/HID addons and the remote-control device-key addon
      pkgs.libusb1
      pkgs.openssl
      pkgs.tpm2-tss

      # Desktop integration, HTTPS, and subprocesses launched by Work
      cacert
      dconf
      glib-networking
      pkgs.shared-mime-info
      pkgs.xdg-utils
      pkgs.zlib
    ];
    profile = ''
      export SSL_CERT_FILE="''${SSL_CERT_FILE:-${cacert}/etc/ssl/certs/ca-bundle.crt}"
      export NIX_SSL_CERT_FILE="''${NIX_SSL_CERT_FILE:-$SSL_CERT_FILE}"
      export NODE_EXTRA_CA_CERTS="''${NODE_EXTRA_CA_CERTS:-$SSL_CERT_FILE}"
      export GIO_EXTRA_MODULES="${glib-networking}/lib/gio/modules:${lib.attrsets.getLib dconf}/lib/gio/modules''${GIO_EXTRA_MODULES:+:$GIO_EXTRA_MODULES}"
      export GDK_PIXBUF_MODULE_FILE="''${GDK_PIXBUF_MODULE_FILE:-${gdk-pixbuf}/lib/gdk-pixbuf-2.0/2.10.0/loaders.cache}"
      export GTK_PATH="/usr/lib/gtk-3.0''${GTK_PATH:+:$GTK_PATH}"
      # Other Linux distributions lack NixOS's graphics driver directory
      if [[ ! -d /run/opengl-driver/lib ]]; then
        export GBM_BACKENDS_PATH="''${GBM_BACKENDS_PATH:-/usr/lib/gbm}"
        export LIBGL_DRIVERS_PATH="''${LIBGL_DRIVERS_PATH:-/usr/lib/dri}"
        export LIBVA_DRIVERS_PATH="''${LIBVA_DRIVERS_PATH:-/usr/lib/dri}"
      fi
    '';
  };

  node = buildFHSEnv (
    fhsArgs
    // {
      pname = "chatgpt-node";
      runScript = "/usr/lib/chatgpt/resources/cua_node/bin/node";
    }
  );

  extensionHost = buildFHSEnv (
    fhsArgs
    // {
      pname = "chatgpt-extension-host";
      runScript = lib.meta.getExe (writeShellApplication {
        name = "chatgpt-extension-host-exec";
        meta.mainProgram = "chatgpt-extension-host-exec";
        text = ''exec "$@"'';
      });
    }
  );

  updater = writeShellApplication {
    name = "chatgpt-update";
    meta.mainProgram = "chatgpt-update";
    runtimeInputs = [ curl ];
    text = ''
      export NIXPKGS_ALLOW_UNFREE=1
      version=$(${lib.meta.getExe python315} ${./chatgpt-update.py})
      exec ${
        lib.strings.escapeShellArgs (nix-update-script {
          attrPath = "chatgpt.unwrapped";
          extraArgs = [
            "--flake"
            "--format"
            "--override-filename=slop/chatgpt.nix"
            "--system=${stdenvNoCC.buildPlatform.system}"
            "--subpackage=updateSources.x86_64-linux"
            "--subpackage=updateSources.aarch64-linux"
          ];
        })
      } --version="$version" "$@"
    '';
  };
in
buildFHSEnv (
  fhsArgs
  // {
    pname = "chatgpt";
    runScript = lib.meta.getExe (writeShellApplication {
      name = "chatgpt-fhs-launcher";
      meta.mainProgram = "chatgpt-fhs-launcher";
      text = ''
        export CHATGPT_EXECUTABLE=/usr/bin/chatgpt
        export CHATGPT_RESOURCES_SOURCE="${payload}/lib/chatgpt/resources"
        export CHATGPT_RESOURCES_CACHE_KEY="${lib.filesystem.baseNameOf "${payload}"}"
        exec ${lib.meta.getExe pluginLauncher} "$@"
      '';
    });
    extraInstallCommands = ''
      cp -r ${payload}/share "$out/share"
      substituteInPlace "$out/share/applications/chatgpt.desktop" \
        --replace-fail 'Exec=chatgpt %U' "Exec=$out/bin/chatgpt %U"

      # Home Manager launches Node REPL from this resource path outside
      # ChatGPT, so its dynamically linked Node also needs an FHS entry
      cp -rs ${payload}/lib "$out/lib"
      chmod u+w "$out/lib/chatgpt/resources/cua_node/bin"
      rm "$out/lib/chatgpt/resources/cua_node/bin/node"
      ln -s ${lib.meta.getExe node} "$out/lib/chatgpt/resources/cua_node/bin/node"
    '';
    passthru = {
      unwrapped = payload;
      inherit (payload) updateSources;
      inherit node extensionHost;
      updateScript = lib.meta.getExe updater;
    };
    meta = {
      description = "ChatGPT desktop with Work and Codex in an FHS environment";
      homepage = "https://learn.chatgpt.com/docs/linux/linux-app";
      license = lib.licenses.unfree;
      platforms = lib.attrsets.attrNames sources;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      mainProgram = "chatgpt";
    };
  }
)
