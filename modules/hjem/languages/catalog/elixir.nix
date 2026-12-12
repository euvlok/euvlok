{ lib, pkgs, ... }:
{
  sessionVariables = {
    MIX_XDG = "true";
  };
  packages = lib.attrsets.attrValues {
    inherit (pkgs.unstable) elixir-ls hex;
    inherit (pkgs.unstable.beamPackages) elixir;
  };
  mitos.languageServers.elixir-ls.command = "elixir-ls";
  mitos.languages = [
    {
      name = "elixir";
      auto-format = true;
      language-servers = [ "elixir-ls" ];
    }
  ];
  zed.extensions = [ "elixir" ];
  zed.languages."Elixir" = {
    language_servers = [ "elixir-ls" ];
    formatter = "language_server";
  };
  zed.lsp.elixir-ls.binary.path = lib.meta.getExe pkgs.unstable.elixir-ls;
}
