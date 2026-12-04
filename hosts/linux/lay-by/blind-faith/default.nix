{
  homeModule,
  sharedModule,
  stylixModule,
}:
_: {
  imports = [
    sharedModule
    ./configuration.nix
    homeModule
    stylixModule
    ../shared/stylix.nix
    {
      euvlok.nixos = {
        gui.enable = true;
        nvidia.enable = true;
        steam.enable = true;
      };
    }
  ];
}
