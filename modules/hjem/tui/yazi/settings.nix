{
  euvlokData,
  lib,
  pkgs,
  ...
}:
let
  keymap = lib.trivial.importTOML (euvlokData + "/yazi/shared/keymap.toml");
in
{
  rum.programs.yazi = {
    settings = lib.trivial.importTOML (euvlokData + "/yazi/shared/yazi.toml");
    keymap = lib.attrsets.recursiveUpdate keymap {
      mgr.prepend_keymap = map (
        binding:
        if binding ? on_darwin then
          (lib.attrsets.removeAttrs binding [ "on_darwin" ])
          // lib.attrsets.optionalAttrs pkgs.stdenvNoCC.hostPlatform.isDarwin { on = binding.on_darwin; }
        else
          binding
      ) keymap.mgr.prepend_keymap;
    };
  };
}
