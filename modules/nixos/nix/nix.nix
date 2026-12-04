{ lib, ... }:
{

  # Determinate's module redirects the NixOS-generated configuration to the
  # supported /etc/nix/nix.custom.conf include.
  determinate.enable = true;

  nix = {
    # Use nonzero I/O shares so rebuilds can progress on a busy disk
    daemonIOSchedPriority = lib.modules.mkDefault 7;

    # Determinate Nix 3.21 makes store optimisation multi-threaded. Running it
    # periodically avoids imposing the cost on every build.
    optimise = {
      automatic = true;
      dates = [ "weekly" ];
    };
  };

  systemd.services.nix-daemon.serviceConfig = {
    CPUQuota = lib.modules.mkDefault "200%";
    CPUWeight = lib.modules.mkDefault 25;
    IOWeight = lib.modules.mkDefault 25;

    # Apply backpressure before the last-resort OOM limit
    MemoryHigh = "60%";
    MemoryMax = "85%";
    MemorySwapMax = "50%";
  };
}
