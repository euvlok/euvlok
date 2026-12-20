{
  config,
  lib,
  options,
  ...
}:
let
  hasPrimaryHjem =
    options ? hjem
    && config.system.primary.user != null
    && config.hjem.users ? ${config.system.primary.user};
  userConfig = config.hjem.users.${config.system.primary.user};

  # launchctl setenv writes literal strings without shell expansion, so skip null
  # entries and values that defer expansion to a shell
  staticSessionVariables = lib.attrsets.filterAttrs (
    _: value:
    (lib.strings.isString value || lib.strings.isPath value)
    && !(lib.strings.hasInfix "$" (toString value))
    && !(lib.strings.hasInfix "'" (toString value))
  ) userConfig.environment.sessionVariables;
in
{
  config = lib.modules.mkIf hasPrimaryHjem {
    launchd.environment.variables = lib.attrsets.mapAttrs (
      _: value: lib.modules.mkDefault (toString value)
    ) staticSessionVariables;
  };
}
