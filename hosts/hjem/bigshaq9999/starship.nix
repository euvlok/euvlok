{ euvlokData, lib, ... }:
{
  rum.programs.starship.enable = true;
  rum.programs.starship.settings = lib.trivial.importTOML (
    euvlokData + "/starship/bigshaq9999/starship.toml"
  );
}
