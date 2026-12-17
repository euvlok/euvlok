{
  flatpakModule,
  frameShellModule,
  frameShellPackages,
  homeModule,
  sharedModule,
}:
_: {
  imports = [
    sharedModule
    ./configuration.nix
    homeModule
    { sops.defaultSopsFile = ../../../../secrets/ashuramaruzxc/shared.yaml; }
    {
      catppuccin = {
        enable = true;
        flavor = "mocha";
        accent = "flamingo";
      };
    }
    flatpakModule
    {
      services.flatpak = {
        enable = true;
        remotes = {
          "flathub" = "https://dl.flathub.org/repo/flathub.flatpakrepo";
          "flathub-beta" = "https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo";
        };
        overrides.global.environment = {
          GDK_BACKEND = "wayland,x11";
          GSK_RENDERER = "vulkan";
          QSG_RHI_BACKEND = "vulkan";
          QT_QPA_PLATFORM = "wayland;xcb";
        };
        runWithoutGui = true;
      };
    }
    frameShellModule
    (
      {
        config,
        lib,
        pkgs,
        ...
      }:
      let
        inherit (pkgs.gst_all_1)
          gst-plugins-bad
          gst-plugins-base
          gst-plugins-good
          gst-plugins-ugly
          gstreamer
          ;
        gstPluginPath = lib.strings.makeSearchPath "lib/gstreamer-1.0" [
          gstreamer.out
          gst-plugins-base
          gst-plugins-good
          gst-plugins-bad
          gst-plugins-ugly
          pkgs.pipewire
        ];
        gstWarmup = pkgs.writeShellApplication {
          name = "frame-shell-gst-warmup";
          runtimeInputs = [ gstreamer.bin ];
          text = ''
            export GST_PLUGIN_SYSTEM_PATH_1_0="${gstPluginPath}"
            if ! gst-inspect-1.0 --exists nvh265enc 2>/dev/null; then
              rm -f "$GST_REGISTRY"
              gst-inspect-1.0 --exists nvh265enc >/dev/null 2>&1 || rm -f "$GST_REGISTRY"
            fi
          '';
        };
      in
      {
        services.frame-shell = {
          enable = true;
          # Enable NVENC alongside Vulkan encode for the NVIDIA GPU
          package = frameShellPackages.server.override { cudaSupport = true; };
          inputUsers = [ "ashuramaru" ];
          steamPackage = config.programs.steam.package;
          settings.openvr-compat-path = "${frameShellPackages.xrizer}/lib/xrizer";
        };
        # Keep Steam's client container from bind-mounting SteamVR's vrclient.so
        # read-only, which breaks SteamVR updates; VRChat sets this per-game.
        environment.sessionVariables.PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES = lib.modules.mkForce null;
        # Work around GStreamer 1.28's nvcodec plugin caching an empty device
        # entry when CUDA context creation fails transiently during scanning;
        # isolate and pre-warm frame-shell's registry before wivrn-server starts.
        systemd.user.services.frame-shell = {
          environment = {
            PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES = lib.modules.mkForce null;
            GST_REGISTRY = "%C/gstreamer-1.0/frame-shell.x86_64.bin";
          };
          serviceConfig.ExecStartPre = lib.meta.getExe gstWarmup;
        };
      }
    )
    {
      euvlok.nixos = {
        nvidia.enable = true;
        plasma.enable = true;
        pplx-decider.enable = true;
        steam.enable = true;
      };
    }
  ];
}
