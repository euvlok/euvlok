{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ./git.nix
    ./ghostty.nix
    ./mitos.nix
    ./mpv.nix
    ./nixcord.nix
    ./ssh.nix
    ./starship.nix
    ../shared/nixcord.nix
  ];

  home.packages = [
    pkgs.euro-office-desktopeditors
  ]
  ++ import ../../../slop/hosts/bigshaq9999/packages.nix { inherit config lib pkgs; };
}
