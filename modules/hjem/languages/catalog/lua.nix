{
  lib,
  pkgs,
  dataHome,
  ...
}:
{
  binPaths = [
    "${dataHome}/luarocks/bin"
  ];
  packages = lib.attrsets.attrValues {
    inherit (pkgs.unstable)
      lua
      luarocks
      lua-language-server
      stylua
      ;
  };
  mitos.languageServers.lua-language-server.command = "lua-language-server";
  mitos.languages = [
    {
      name = "lua";
      auto-format = true;
      language-servers = [ "lua-language-server" ];
    }
  ];
  zed.extensions = [
    "lua"
    "luau"
  ];
  zed.languages."Lua" = {
    language_servers = [ "lua-language-server" ];
    formatter.external = {
      command = "stylua";
      arguments = [
        "--stdin-filepath"
        "{buffer_path}"
        "-"
      ];
    };
  };
  zed.lsp.lua-language-server = {
    binary.path = lib.meta.getExe pkgs.unstable.lua-language-server;
    settings.Lua.workspace.checkThirdParty = "Disable";
  };
}
