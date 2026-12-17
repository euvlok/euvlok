{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.euvlok.nixos.pplx-decider;

  # Use prebuilt CUDA wheels to avoid compiling PyTorch from source
  python = pkgs.python3.override {
    packageOverrides = _final: prev: {
      torch = prev.torch-bin;
      torchvision = prev.torchvision-bin;
    };
  };

  defaultPackage =
    pkgs.writers.makePythonWriter python python.pkgs pkgs.buildPackages.python3Packages
      "/bin/pplx-decider"
      {
        libraries =
          lib.attrsets.attrValues {
            inherit (python.pkgs)
              fastapi
              flash-linear-attention
              huggingface-hub
              pillow
              pydantic
              safetensors
              torch
              torchvision
              transformers
              uvicorn
              ;
          }
          ++ (python.pkgs.uvicorn.optional-dependencies.standard or [ ]);
        makeWrapperArgs = [
          "--prefix"
          "PATH"
          ":"
          (lib.strings.makeBinPath [ pkgs.stdenv.cc ])
          "--prefix"
          "LD_LIBRARY_PATH"
          ":"
          "/run/opengl-driver/lib"
        ];
      }
      ./server.py;
in
{
  options.euvlok.nixos.pplx-decider = {
    enable = lib.options.mkEnableOption "Perplexity Decider local FastAPI service";

    package = lib.options.mkOption {
      type = lib.types.package;
      default = defaultPackage;
      defaultText = lib.options.literalExpression "pkgs.writers.makePythonWriter ... ./server.py";
      description = "Wrapped pplx-decider FastAPI server package";
    };

    host = lib.options.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "Address on which the HTTP server listens";
    };

    port = lib.options.mkOption {
      type = lib.types.port;
      default = 8001;
      description = "TCP port on which the HTTP server listens";
    };

    openFirewall = lib.options.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Open the configured TCP port in the firewall";
    };

    model = lib.options.mkOption {
      type = lib.types.str;
      default = "perplexity-ai/pplx-decider-flash-v1.3";
      description = "Hugging Face model ID or local checkpoint directory";
    };

    mode = lib.options.mkOption {
      type = lib.types.enum [
        "isolated"
        "separate"
      ];
      default = "isolated";
      description = "Multi-question inference mode for pplx_decider";
    };

    fast = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Enable the packed CUDA fast path";
    };

    fp8 = lib.options.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Quantize decoder linears to FP8 on CPU before moving to CUDA";
    };

    maxLength = lib.options.mkOption {
      type = lib.types.ints.positive;
      default = 32768;
      description = "Maximum sequence length accepted by Decider";
    };

    hfTokenFile = lib.options.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Path to a Hugging Face token file loaded via LoadCredential";
    };

    environmentFile = lib.options.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "Path to an environment file loaded via EnvironmentFile";
    };

    cacheDir = lib.options.mkOption {
      type = lib.types.str;
      default = "/var/cache/pplx-decider";
      description = "Persistent directory for Hugging Face weights and Triton caches";
    };

    extraEnvironment = lib.options.mkOption {
      type = lib.types.attrsOf lib.types.str;
      default = { };
      example = {
        HF_HUB_OFFLINE = "1";
      };
      description = "Extra environment variables passed to the service";
    };
  };

  config = lib.modules.mkIf cfg.enable {
    assertions = [
      {
        assertion =
          (config.euvlok.nixos.nvidia.enable or false) || (config.nixpkgs.config.cudaSupport or false);
        message = "euvlok.nixos.pplx-decider requires euvlok.nixos.nvidia.enable or nixpkgs.config.cudaSupport";
      }
    ];

    systemd.services.pplx-decider = {
      description = "Perplexity Decider local FastAPI service";
      after = [ "network-online.target" ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];
      path = [ pkgs.stdenv.cc ];

      environment = {
        HOME = "/var/lib/pplx-decider";
        LD_LIBRARY_PATH = "/run/opengl-driver/lib";
        XDG_CACHE_HOME = cfg.cacheDir;
        HF_HOME = "${cfg.cacheDir}/huggingface";
        TRITON_CACHE_DIR = "${cfg.cacheDir}/triton";
        TRITON_DEFAULT_FP_FUSION = "1";
        HF_XET_HIGH_PERFORMANCE = "1";
        PYTORCH_CUDA_ALLOC_CONF = "expandable_segments:True";
        PYTHONUNBUFFERED = "1";
        MODEL_ID = cfg.model;
        DECIDER_MODE = cfg.mode;
        USE_FAST = lib.trivial.boolToString cfg.fast;
        USE_FP8 = lib.trivial.boolToString cfg.fp8;
        MAX_LENGTH = toString cfg.maxLength;
      }
      // cfg.extraEnvironment;

      serviceConfig = {
        Type = "exec";
        ExecStart = lib.strings.escapeShellArgs [
          (lib.meta.getExe cfg.package)
          "--host"
          cfg.host
          "--port"
          (toString cfg.port)
        ];
        Restart = "on-failure";
        RestartSec = "5s";

        DynamicUser = true;
        StateDirectory = "pplx-decider";
        CacheDirectory = "pplx-decider";
        WorkingDirectory = "/var/lib/pplx-decider";
        SupplementaryGroups = [
          "video"
          "render"
        ];

        AmbientCapabilities = [ "" ];
        CapabilityBoundingSet = [ "" ];
        DeviceAllow = [
          "char-nvidiactl"
          "char-nvidia-caps"
          "char-nvidia-frontend"
          "char-nvidia-uvm"
          "char-drm"
        ];
        DevicePolicy = "closed";
        LockPersonality = true;
        # Triton JIT compiles and loads shared libraries at runtime
        MemoryDenyWriteExecute = false;
        NoNewPrivileges = true;
        PrivateDevices = false;
        PrivateMounts = true;
        PrivateTmp = true;
        # PyTorch and CUDA read /proc/meminfo and /proc/driver/nvidia
        ProcSubset = "all";
        ProtectClock = true;
        ProtectControlGroups = true;
        ProtectHome = true;
        ProtectHostname = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        ProtectProc = "invisible";
        ProtectSystem = "strict";
        RemoveIPC = true;
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        SystemCallArchitectures = "native";
        SystemCallErrorNumber = "EPERM";
        SystemCallFilter = [
          "@system-service"
          "@resources"
          "~@privileged"
        ];
        UMask = "0077";
      }
      // lib.attrsets.optionalAttrs (cfg.environmentFile != null) {
        EnvironmentFile = [ cfg.environmentFile ];
      }
      // lib.attrsets.optionalAttrs (cfg.hfTokenFile != null) {
        LoadCredential = [ "hf-token:${cfg.hfTokenFile}" ];
      }
      // lib.attrsets.optionalAttrs (cfg.cacheDir != "/var/cache/pplx-decider") {
        ReadWritePaths = [ cfg.cacheDir ];
      };
    };

    networking.firewall.allowedTCPPorts = lib.lists.optional cfg.openFirewall cfg.port;
  };
}
