{
  pkgs,
  lib,
  config,
  ...
}:
let
  encryptedZfsPools = [
    "ssdpool"
    "hddpool"
  ];
  mkInitrdZfsUnlockService =
    index: pool:
    lib.attrsets.nameValuePair "zfs-unlock-${pool}" {
      description = "Unlock ZFS pool ${pool} via LUKS2 keyfile";
      requires = [ "sysroot-etc.mount" ];
      after = [
        "sysroot-etc.mount"
        "systemd-modules-load.service"
        "systemd-udev-trigger.service"
      ]
      ++
        lib.lists.optional (index > 0)
          "zfs-unlock-${lib.lists.elemAt encryptedZfsPools (index - 1)}.service";
      before = [
        "initrd-fs.target"
        "initrd-switch-root.target"
      ];
      wantedBy = [ "initrd-fs.target" ];
      unitConfig = {
        DefaultDependencies = false;
        ConditionPathExists = "/sysroot/etc/zfs-keys/${pool}.luks";
      };
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        KeyringMode = "shared";
        TimeoutSec = "infinity";
      };
      script = ''
        zpool="${config.boot.zfs.package}/sbin/zpool"
        zfs="${config.boot.zfs.package}/sbin/zfs"
        cryptsetup="${config.boot.initrd.systemd.package}/bin/systemd-cryptsetup"
        if ! "$zpool" list -H "${pool}" >/dev/null 2>&1; then
          for _ in $(${pkgs.coreutils}/bin/seq 1 30); do
            "$zpool" import -d /dev/disk/by-id -N "${pool}" && break
            ${pkgs.coreutils}/bin/sleep 1
          done
          "$zpool" list -H "${pool}" >/dev/null 2>&1
        fi
        if [ "$("$zfs" get -H -o value keystatus "${pool}")" = "available" ]; then
          exit 0
        fi
        cleanup() {
          "$cryptsetup" detach "zfskey-${pool}" 2>/dev/null || true
        }
        trap cleanup EXIT
        cleanup
        "$cryptsetup" attach "zfskey-${pool}" "/sysroot/etc/zfs-keys/${pool}.luks" none fido2-device=auto,tries=0
        ${pkgs.coreutils}/bin/head -c 32 "/dev/mapper/zfskey-${pool}" | "$zfs" load-key -L prompt "${pool}"
      '';
    };
in
{
  imports = [
    {
      fileSystems =
        lib.attrsets.mapAttrs
          (
            mount: dataset:
            {
              device = dataset;
              fsType = "zfs";
            }
            // lib.attrsets.optionalAttrs (lib.strings.hasPrefix "/var" mount) {
              neededForBoot = true;
            }
          )
          {
            "/" = "rpool/root";
            "/nix" = "rpool/nix";
            "/var" = "rpool/var";
            "/var/log" = "rpool/var/log";
            "/var/cache" = "rpool/var/cache";
            "/var/lib/machines" = "rpool/var/lib/machines";
            "/var/lib/docker" = "rpool/var/lib/docker";
            "/var/lib/sops" = "rpool/var/lib/sops";
            "/etc" = "rpool/etc";
            "/Users" = "rpool/Users";
          };
    }
  ];

  nixpkgs.hostPlatform = lib.modules.mkDefault "x86_64-linux";
  boot = {
    kernelPackages = pkgs.linuxPackages_latest;
    kernel.sysctl = {
      "kernel.nmi_watchdog" = 1;
      "vm.compaction_proactiveness" = 20;
      "vm.defrag_mode" = 1;
      "vm.dirty_background_bytes" = 536870912;
      "vm.dirty_bytes" = 4294967296;
      "vm.min_free_kbytes" = 1048576;
      "vm.vfs_cache_pressure" = 50;
      "vm.watermark_scale_factor" = 100;
    };
    kernelModules = [
      "kvm-amd"
      "zenpower"
      "dm-crypt"
      # misc
      "loop"
      "hid_apple"
      "hid_playstation" # for some reason dualsense acts as a mouse if it's not loaded early on
      "v4l2loopback" # scrcpy
    ];
    extraModulePackages = lib.attrsets.attrValues {
      inherit (config.boot.kernelPackages) zenpower v4l2loopback;
    };
    kernelParams = [
      ### ------------------------------------ ###
      # if thunderbolt turned off
      # "ip=192.168.1.100::192.168.1.1:255.255.255.0::enp5s0:dhcp"
      # "ip=192.168.1.110::192.168.1.1:255.255.255.0::enp7s0:dhcp"
      # if thunerbolt turned on
      # "ip=192.168.1.100::192.168.1.1:255.255.255.0::enp57s0:dhcp"
      # "ip=192.168.1.110::192.168.1.1:255.255.255.0::enp59s0:dhcp"
      ### ------------------------------------ ###
      "video=DP-1:2560x1440@120"
      "video=DP-2:2560x1440@120"
      "video=DP-3:2560x1440@120"
      "video=DP-4:2560x1440@120"
      "video=HDMI1:2560x1440@120"
      ### ------------------------------------ ###
      "iommu=pt"
      "amd_pstate=active"
      ### ------------------------------------ ###
      "transparent_hugepage=always"
      "thp_anon=16K:always;2M:always"
      ### ------------------------------------ ###
      "pcie_aspm=default"
    ];
    # The world default regdomain (00) disables 6 GHz for the Steam Frame
    # adapter, and rtw89 power saving causes latency spikes on its link
    extraModprobeConfig = ''
      options hid_apple fnmode=2
      options cfg80211 ieee80211_regdom=UA
      options rtw89_core disable_ps_mode=Y
      options zfs zfs_arc_min=8589934592
      options zfs zfs_arc_max=51539607552
      options zfs zfs_dirty_data_max=8589934592
      options zfs zfs_txg_timeout=10
      options zfs zfs_vdev_sync_read_max_active=32
      options zfs zfs_vdev_async_read_max_active=16
      options zfs zfs_vdev_sync_write_max_active=32
      options zfs zfs_vdev_async_write_max_active=32
    '';
    tmp = {
      useTmpfs = true;
      tmpfsSize = "50%";
    };
    zfs = {
      package = pkgs.zfs_2_4;
      devNodes = "/dev/disk/by-id";
      pools.rpool.devNodes = "/dev/mapper";
      requestEncryptionCredentials = false;
    };
    # Blacklisted Kernel modules do not change
    blacklistedKernelModules = [
      "i915"
      "amdgpu"
      "nouveau"
      "k10temp"
    ];
    supportedFilesystems = {
      btrfs = true;
      xfs = true;
      ntfs = true;
      zfs = true;
    };
    binfmt.emulatedSystems = [ "aarch64-linux" ];
  };
  boot.loader = {
    limine = {
      enable = true;
      enableNg = true;
      maxGenerations = 15;
      secureBoot.enable = true;
      validateChecksums = true;
      panicOnChecksumMismatch = true;
    };
    generationsDir.copyKernels = true;
    efi.canTouchEfiVariables = true;
    efi.efiSysMountPoint = "/boot";
    timeout = 30;
  };
  ### ----------------BOOT------------------- ###
  fileSystems."/boot" = {
    device = "/dev/disk/by-uuid/D96D-35FF";
    fsType = "vfat";
    options = [
      "fmask=0022"
      "dmask=0022"
    ];
  };
  ### ----------------BOOT------------------- ###

  boot.initrd = {
    ### ---------------------LUKS--------------------- ###
    luks = {
      mitigateDMAAttacks = true;
      devices."rpool-crypt" = {
        device = "/dev/disk/by-uuid/b1cd263b-4188-4673-a794-6f6b98c15233";
        allowDiscards = true;
        bypassWorkqueues = true;
        crypttabExtraOpts = [ "fido2-device=auto" ];
      };
    };
    ### ---------------------LUKS--------------------- ###

    systemd.services = {
      zfs-import-rpool.after = [ "cryptsetup.target" ];
    }
    // lib.attrsets.listToAttrs (lib.lists.imap0 mkInitrdZfsUnlockService encryptedZfsPools);

    network.enable = true;
    availableKernelModules = [
      "xhci_pci"
      "thunderbolt"
      "nvme"
      "uas"
      "usb_storage"
      "usbhid"
      "sd_mod"
      "ahci"
      # network
      "atlantic"
      "igc"
    ];
    kernelModules = [
      # modules
      "loop"
      "vfat"
      # vfat filename encodings
      "nls_cp437"
      "nls_iso8859-1"
    ];
    supportedFilesystems = config.boot.supportedFilesystems;
  };
  fileSystems."/home/ashuramaru" = {
    device = "/Users/ashuramaru";
    fsType = "none";
    options = [ "bind" ];
  };

  ### ---------------ssdpool-------------------- ###
  fileSystems."/srv/library" = {
    device = "ssdpool/library";
    fsType = "zfs";
  };
  ### ---------------ssdpool-------------------- ###

  ### ---------------satapool-------------------- ###
  fileSystems."/srv/games" = {
    device = "satapool/games";
    fsType = "zfs";
  };
  ### ---------------satapool-------------------- ###

  ### ---------------hddpool-------------------- ###
  fileSystems."/var/lib/backup/unsigned-int32" = {
    device = "hddpool/backup/unsigned-int32";
    fsType = "zfs";
  };
  fileSystems."/var/lib/backup/unsigned-int64" = {
    device = "hddpool/backup/unsigned-int64";
    fsType = "zfs";
  };
  fileSystems."/var/lib/backup/shared" = {
    device = "hddpool/backup/shared";
    fsType = "zfs";
  };
  fileSystems."/var/lib/backup/timemachine" = {
    device = "hddpool/backup/timemachine";
    fsType = "zfs";
  };
  fileSystems."/srv/data" = {
    device = "hddpool/data";
    fsType = "zfs";
  };
  ### ---------------hddpool-------------------- ###

  services.zfs = {
    autoScrub = {
      enable = true;
      interval = "monthly";
    };
    trim = {
      enable = true;
      interval = "weekly";
    };
  };
  services.udev.extraRules = ''
    ACTION=="add|change", KERNEL=="nvme[0-9]*n[0-9]*", ATTR{queue/scheduler}="none"
    ACTION=="add|change", KERNEL=="sd[a-z]", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="none"
  '';
  system.fsPackages = [ pkgs.sshfs ];
}
