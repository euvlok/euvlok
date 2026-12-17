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
      { config, lib, ... }:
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
        systemd.user.services.frame-shell.environment.PRESSURE_VESSEL_IMPORT_OPENXR_1_RUNTIMES =
          lib.modules.mkForce null;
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
