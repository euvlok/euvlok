{ euvlokData, lib, ... }:
{
  euvlok.home.mitos.settings = lib.trivial.importTOML (euvlokData + "/mitos/shared/config.toml");
}
