{
  config,
  lib,
  options,
  ...
}:
let
  hasPrimaryHjem =
    options ? hjem
    && config.system.primaryUser != null
    && config.hjem.users ? ${config.system.primaryUser};
  userConfig = config.hjem.users.${config.system.primaryUser};

  # launchctl setenv writes literal strings without shell expansion, so skip null
  # entries and values that defer expansion to a shell
  staticSessionVariables = lib.attrsets.filterAttrs (
    _: value:
    (lib.strings.isString value || lib.strings.isPath value)
    && !(lib.strings.hasInfix "$" (toString value))
    && !(lib.strings.hasInfix "'" (toString value))
  ) userConfig.environment.sessionVariables;

  launchdSessionVariables = lib.attrsets.intersectAttrs staticSessionVariables config.launchd.user.envVariables;
in
{
  config = lib.modules.mkIf hasPrimaryHjem {
    launchd.user = {
      envVariables = lib.attrsets.mapAttrs (
        _: value: lib.modules.mkDefault (toString value)
      ) staticSessionVariables;

      agents = {
        # launchd.user.envVariables only runs during activation; re-apply on login so GUI
        # apps and user agents keep XDG paths after reboot
        xdg-env = lib.modules.mkIf (launchdSessionVariables != { }) {
          script = ''
            set -e
            ${lib.strings.concatMapAttrsStringSep "\n" (
              name: value:
              "/bin/launchctl setenv ${lib.strings.escapeShellArg name} ${lib.strings.escapeShellArg value}"
            ) launchdSessionVariables}
          '';
          serviceConfig.RunAtLoad = true;
        };

        gnupg-agent =
          lib.modules.mkIf (config.programs.gnupg.agent.enable && (launchdSessionVariables ? GNUPGHOME))
            {
              serviceConfig.EnvironmentVariables.GNUPGHOME = lib.modules.mkDefault launchdSessionVariables.GNUPGHOME;
            };
      };
    };
  };
}
