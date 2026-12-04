{
  diskoModule,
  flatpakModule,
  homeModule,
  raspberryPiModules,
  sharedModule,
}:
_: {
  imports = [
    sharedModule
    ./configuration.nix
    homeModule
    diskoModule
  ]
  ++ raspberryPiModules
  ++ [
    { sops.defaultSopsFile = ../../../../../secrets/ashuramaruzxc/shared.yaml; }
    {
      catppuccin = {
        enable = true;
        flavor = "mocha";
        accent = "flamingo";
      };
    }
    flatpakModule
    {
      services.flatpak = {
        enable = true;
        runWithoutGui = false;
        remotes = {
          "flathub" = "https://dl.flathub.org/repo/flathub.flatpakrepo";
          "flathub-beta" = "https://dl.flathub.org/beta-repo/flathub-beta.flatpakrepo";
        };
      };
    }
    { euvlok.nixos.plasma.enable = true; }
  ];
}
