{
  lib,
  callPackage,
  path,
  buildFHSEnv,
  cacert,
  glib-networking,
  dconf,
  gdk-pixbuf,
  writeShellApplication,
}:

let
  payload = callPackage ./rpm.nix { };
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
  updater = callPackage ./updater.nix { };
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
        export CHATGPT_RESOURCES_CACHE_KEY="${lib.filesystem.baseNameOf (toString payload)}"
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
      inherit (payload.meta) platforms;
      sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
      mainProgram = "chatgpt";
    };
  }
)
