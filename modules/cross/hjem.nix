{ euvlokInputs }:
{
  _class,
  config,
  lib,
  pkgs,
  ...
}:
let
  darwin = _class == "darwin";
  users = lib.attrsets.filterAttrs (
    _: profile: profile.enable && profile.euvlok.home.activation != ""
  ) config.hjem.users;
  afterLink = pkgs.writeShellScript "hjem-after-link" ''
    set -e
    case "$(id -un)" in
      ${lib.strings.concatMapAttrsStringSep "\n" (_: profile: ''
        ${lib.strings.escapeShellArg profile.user})
          cd "$HOME"
          export PATH=${lib.strings.escapeShellArg "/etc/profiles/per-user/${profile.user}/bin"}:/run/current-system/sw/bin:"$PATH"
          source ${profile.environment.loadEnv}
          ${profile.euvlok.home.activation}
          ;;
      '') users}
    esac
  '';
in
{
  imports = [ euvlokInputs.hjem.${if darwin then "darwinModules" else "nixosModules"}.default ];
  config = lib.modules.mkMerge [
    {
      hjem.extraModules = [ euvlokInputs.self.hjemModules.core ];
      assertions = [
        {
          assertion = config.hjem.linker != null || users == { };
          message = "Hjem post-link commands require the manifest linker, not systemd-tmpfiles.";
        }
      ];
    }
    (lib.attrsets.optionalAttrs darwin {
      # Keep .app-only user packages in per-user profiles for link-nix-apps
      environment.pathsToLink = [ "/Applications" ];
    })
    (lib.attrsets.optionalAttrs (!darwin) {
      systemd.services."hjem-activate@" = lib.modules.mkIf (config.hjem.linker != null && users != { }) {
        serviceConfig.ExecStartPost = afterLink;
      };
    })
  ];
  options = lib.attrsets.optionalAttrs darwin {
    hjem.cli.package = lib.options.mkOption {
      apply =
        cli:
        pkgs.writeShellApplication {
          name = "hjem";
          text = ''
            if [[ ''${1:-} != internal || ''${2:-} != activate ]]; then
              exec ${lib.meta.getExe cli} "$@"
            fi
            ${lib.meta.getExe cli} "$@"
            exec ${afterLink} >&2
          '';
        };
    };
  };
}
