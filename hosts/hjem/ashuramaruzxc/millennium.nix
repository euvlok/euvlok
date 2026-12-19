{ pkgs, ... }:
{
  euvlok.home.millennium.plugins = [
    pkgs.millennium-extendium
    pkgs.millennium-size-on-disk
  ];
}
