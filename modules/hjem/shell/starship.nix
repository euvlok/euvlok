{ config, lib, ... }:
{
  rum.programs.starship.integrations.nushell.enable = true;
  environment.sessionVariables.STARSHIP_CONFIG = lib.mkIf config.rum.programs.starship.enable "${config.xdg.config.directory}/starship.toml";
}
