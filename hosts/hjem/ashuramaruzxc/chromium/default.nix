{ euvlokData, lib, ... }:
{
  euvlok.home.chromium = {
    enable = true;
    browser = lib.modules.mkDefault "helium-browser";
    extraExtensions = lib.trivial.importJSON (euvlokData + "/chromium/ashuramaruzxc/extensions.json");
  };
}
