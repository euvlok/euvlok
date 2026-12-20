{ lib, pkgs, ... }:
let
  hostKey = "/etc/ssh/ssh_host_mldsa44_ed25519_key";
in
{
  environment.files = {
    "ssh/sshd_config.d/099-host-keys.conf".text = "HostKey ${hostKey}";
    "ssh/sshd_config.d/101-authorized-keys.conf".text = ''
      AuthorizedKeysCommand /bin/cat /etc/ssh/nix_authorized_keys.d/%u
      AuthorizedKeysCommandUser _sshd
    '';
    "ssh/nix_authorized_keys.d/ashuramaru".text = lib.strings.concatLines (
      import ../../../keys/ashuramaru.nix
    );
  };

  system.activation.steps.openssh = {
    deps = [ "files" ];
    text = ''
      if [[ ! -s ${hostKey} ]]; then
        ${lib.meta.getExe' pkgs.openssh "ssh-keygen"} -t mldsa44-ed25519 -C "" -N "" -f ${hostKey}
      fi
      if ! /bin/launchctl print system/com.openssh.sshd >/dev/null 2>&1; then
        /bin/launchctl enable system/com.openssh.sshd
        /bin/launchctl bootstrap system /System/Library/LaunchDaemons/ssh.plist
      fi
    '';
  };
}
