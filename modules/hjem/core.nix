{ lib, ... }:
{
  imports = [
    ../data.nix
    ./xdg.nix
  ];

  options.euvlok.home.activation = lib.options.mkOption {
    type = lib.types.lines;
    default = "";
    description = "Bash commands run as this user after Hjem links their files.";
  };
}
