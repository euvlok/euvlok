{
  configurationModule,
  homeModule,
  sharedModule,
  stylixModule,
}:
_: {
  imports = [
    sharedModule
    configurationModule
    homeModule
    stylixModule
    ../../shared/stylix.nix
    {
      euvlok.nixos = {
        gui.enable = true;
        nvidia.enable = true;
        steam.enable = true;
      };
    }
  ];
}
