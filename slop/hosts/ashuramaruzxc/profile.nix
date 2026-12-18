{ pkgs, ... }:
{
  imports = [
    ../../mcp
    ../../skills
    ./agents
  ];

  packages = [ pkgs.cf ];
}
