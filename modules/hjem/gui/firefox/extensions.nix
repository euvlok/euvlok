{
  buildFirefoxXpiAddon,
  euvlokData,
  lib,
}:
lib.attrsets.mapAttrs (pname: pin: buildFirefoxXpiAddon (pin // { inherit pname; })) (
  lib.trivial.importJSON (euvlokData + "/firefox/shared/lock.json")
)
