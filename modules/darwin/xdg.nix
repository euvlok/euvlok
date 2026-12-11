{
  config,
  lib,
  options,
  pkgs,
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
    value != null
    && (builtins.isString value || builtins.isPath value)
    && !(lib.strings.hasInfix "$" (toString value))
    && !(lib.strings.hasInfix "'" (toString value))
  ) userConfig.environment.sessionVariables;

  launchdSessionVariables = lib.attrsets.mapAttrs (_: toString) staticSessionVariables;

  setenvScript = pkgs.writeShellApplication {
    name = "euvlok-launchd-xdg-env";
    meta.mainProgram = "euvlok-launchd-xdg-env";
    text = lib.strings.concatStringsSep "\n" (
      lib.attrsets.mapAttrsToList (
        name: value:
        "/bin/launchctl setenv ${lib.strings.escapeShellArg name} ${lib.strings.escapeShellArg value}"
      ) launchdSessionVariables
    );
  };
in
{
  config = lib.modules.mkIf hasPrimaryHjem {
    launchd.user = {
      envVariables = lib.attrsets.mapAttrs (_: lib.modules.mkDefault) launchdSessionVariables;

      agents = {
        # launchd.user.envVariables only runs during activation; re-apply on login so GUI
        # apps and user agents keep XDG paths after reboot
        xdg-env = lib.modules.mkIf (launchdSessionVariables != { }) {
          serviceConfig = {
            ProgramArguments = [ (lib.meta.getExe setenvScript) ];
            RunAtLoad = true;
          };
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
