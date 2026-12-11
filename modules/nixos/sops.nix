{ euvlokInputs }:
{
  lib,
  ...
}:
{
  imports = [ euvlokInputs.sops-nix.nixosModules.sops ];
  sops = {
    age.keyFile = lib.modules.mkDefault "/var/lib/sops/age/keys.txt";
    # Override sops-nix's own mkDefault (priority 1000), which otherwise
    # concatenates with another mkDefault on listOf options
    age.sshKeyPaths = lib.modules.mkOverride 900 [ ];
    gnupg.sshKeyPaths = lib.modules.mkOverride 900 [ ];
  };
}
