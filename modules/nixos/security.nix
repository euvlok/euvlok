{ config, lib, ... }:
{
  options.euvlok.nixos.security.enable = lib.options.mkEnableOption "the shared security policy" // {
    default = true;
  };

  config = lib.modules.mkIf config.euvlok.nixos.security.enable {
    security = {
      rtkit.enable = config.services.xserver.enable;
      polkit.enable = true;
      sudo.enable = false;
      sudo-rs.enable = true;
      sudo-rs.execWheelOnly = true;
    };

    # Baseline kernel and network stack hardening safe across both desktop and
    # server hosts; priority 900 beats NixOS mkDefault (1000) while letting any
    # host override at normal priority (100)
    boot.kernel.sysctl = lib.attrsets.mapAttrs (_: lib.modules.mkOverride 900) {
      # Infoleaks and debugging
      "kernel.kptr_restrict" = 2;
      "kernel.dmesg_restrict" = 1;
      "kernel.perf_event_paranoid" = 2;
      "kernel.yama.ptrace_scope" = 1;
      "fs.suid_dumpable" = 0;

      # Kernel exploit primitive reduction
      "kernel.unprivileged_bpf_disabled" = 1;
      "net.core.bpf_jit_harden" = 2;
      "vm.unprivileged_userfaultfd" = 0;
      "vm.mmap_min_addr" = 65536;
      "dev.tty.ldisc_autoload" = 0;
      "fs.protected_hardlinks" = 1;
      "fs.protected_symlinks" = 1;
      "fs.protected_fifos" = 2;
      "fs.protected_regular" = 2;

      # Network stack hardening (preserves NAT forwarding, loose RPF, and BBR)
      "net.ipv4.conf.all.accept_redirects" = 0;
      "net.ipv4.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.secure_redirects" = 0;
      "net.ipv4.conf.default.secure_redirects" = 0;
      "net.ipv4.conf.all.send_redirects" = 0;
      "net.ipv4.conf.default.send_redirects" = 0;
      "net.ipv6.conf.all.accept_redirects" = 0;
      "net.ipv6.conf.default.accept_redirects" = 0;
      "net.ipv4.conf.all.accept_source_route" = 0;
      "net.ipv4.conf.default.accept_source_route" = 0;
      "net.ipv6.conf.all.accept_source_route" = 0;
      "net.ipv6.conf.default.accept_source_route" = 0;
      "net.ipv4.tcp_syncookies" = 1;
      "net.ipv4.tcp_rfc1337" = 1;
      "net.ipv4.icmp_echo_ignore_broadcasts" = 1;
      "net.ipv4.icmp_ignore_bogus_error_responses" = 1;
    };
  };
}
