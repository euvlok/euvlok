{
  pkgs,
  config,
  lib,
  ...
}:
{
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
    extraPackages = lib.attrsets.attrValues { inherit (pkgs) gvproxy tun2socks; };
    extraRuntimes = [ pkgs.gvisor ];
    autoPrune = {
      enable = true;
      dates = "daily";
    };
    defaultNetwork.settings = {
      dns_enabled = true;
    };
  };
  virtualisation.containers.containersConf.settings.engine.compose_providers = [
    (lib.meta.getExe pkgs.podman-compose)
  ];
  virtualisation.oci-containers.backend = "podman";
  hardware.nvidia-container-toolkit = lib.attrsets.optionalAttrs config.euvlok.nixos.nvidia.enable {
    enable = true;
    mount-nvidia-executables = true;
  };

  systemd.timers."podman-auto-update".wantedBy = [ "timers.target" ];
  environment.systemPackages = [ pkgs.distrobox ];
  users.groups.podman.members = [ "ashuramaru" ];
}
