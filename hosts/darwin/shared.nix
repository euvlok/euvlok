{
  config,
  lib,
  pkgs,
  ...
}:
{
  environment = {
    system.packages = lib.attrsets.attrValues {
      inherit (pkgs) gnupg nix-index tailscale;
    };
    interactiveShellInit = ''
      if [ -t 0 ]; then
        export GPG_TTY="$(tty)"
      fi
      source ${pkgs.nix-index}/etc/profile.d/command-not-found.sh
    '';
  };

  launchd = {
    daemons.tailscaled.config = {
      Label = "com.tailscale.tailscaled";
      ProgramArguments = [ (lib.meta.getExe' pkgs.tailscale "tailscaled") ];
      RunAtLoad = true;
    };
    agents.gnupg-agent.config = {
      ProgramArguments = [
        (lib.meta.getExe' pkgs.gnupg "gpg-connect-agent")
        "/bye"
      ];
      KeepAlive.SuccessfulExit = false;
      EnvironmentVariables = lib.attrsets.intersectAttrs {
        GNUPGHOME = null;
      } config.launchd.environment.variables;
    };
  };

  system.activation.steps.keyboard.text = ''
    /usr/bin/hidutil property --set '{"UserKeyMapping":[]}' > /dev/null
  '';
}
