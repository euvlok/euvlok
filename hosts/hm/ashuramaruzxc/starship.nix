{ euvlokData, lib, ... }:
{
  home.sessionVariables.VIRTUAL_ENV_DISABLE_PROMPT = "1";

  programs.starship.enable = true;
  programs.starship.settings = lib.trivial.importTOML (
    euvlokData + "/starship/ashuramaruzxc/starship.toml"
  );
}
