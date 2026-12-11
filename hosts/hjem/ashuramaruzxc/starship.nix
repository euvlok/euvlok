{ euvlokData, lib, ... }:
{
  environment.sessionVariables.VIRTUAL_ENV_DISABLE_PROMPT = "1";

  rum.programs.starship.enable = true;
  rum.programs.starship.settings = lib.trivial.importTOML (
    euvlokData + "/starship/ashuramaruzxc/starship.toml"
  );
}
