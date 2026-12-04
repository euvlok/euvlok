{ euvlokData, lib, ... }:
{
  programs.starship.enable = true;
  programs.starship.settings = lib.trivial.importTOML (
    euvlokData + "/starship/bigshaq9999/starship.toml"
  );
}
