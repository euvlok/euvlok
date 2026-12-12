{
  config,
  lib,
  ...
}:
let
  cfg = config.euvlok.nix.buildParallelism;
in
{

  options.euvlok.nix.buildParallelism = {
    maxJobs = lib.options.mkOption {
      type = lib.types.either lib.types.ints.positive (lib.types.enum [ "auto" ]);
      default = 1;
      description = "Maximum number of simultaneous local builds; auto lets Nix choose from the CPU count.";
    };

    cores = lib.options.mkOption {
      type = lib.types.ints.unsigned;
      default = 2;
      description = "CPU cores requested per build; zero leaves Nix's all-cores default unchanged.";
    };
  };

  config.euvlok.nix.settings = {
    cores = lib.modules.mkIf (cfg.cores != 0) (lib.modules.mkDefault cfg.cores);
    max-jobs = lib.modules.mkIf (cfg.maxJobs != "auto") (lib.modules.mkDefault cfg.maxJobs);
  };
}
