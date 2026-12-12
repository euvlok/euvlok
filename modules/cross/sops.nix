{ euvlokInputs }:
{ _class, lib, ... }:
let
  # On NixOS, override the upstream mkDefault so the SSH key lists do not merge
  sshKeyPaths =
    if _class == "nixos" then lib.modules.mkOverride 900 [ ] else lib.modules.mkDefault [ ];
in
{
  imports = [ euvlokInputs.sops-nix."${_class}Modules".sops ];
  sops = {
    age.keyFile = lib.modules.mkDefault "/var/lib/sops/age/keys.txt";
    age.sshKeyPaths = sshKeyPaths;
    gnupg.sshKeyPaths = sshKeyPaths;
  };
}
