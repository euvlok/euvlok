{
  buildFirefoxXpiAddon,
  euvlokData,
  lib,
}:
lib.attrsets.mapAttrs (pname: pin: buildFirefoxXpiAddon (pin // { inherit pname; })) (
  lib.trivial.importJSON (euvlokData + "/firefox/ashuramaruzxc/lock.json")
  // lib.trivial.importJSON ../../../../slop/firefox/steam/lock.json
)
