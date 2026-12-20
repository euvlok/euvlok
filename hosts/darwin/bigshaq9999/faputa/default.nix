{
  homeModule,
  sharedModules,
}:
_: {
  imports = sharedModules ++ [
    ../../shared.nix
    ./configuration.nix
    homeModule
    ./system.nix
    ./fonts.nix
    ./brew.nix
  ];
}
