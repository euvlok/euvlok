{
  euvlokData,
  lib,
  pkgs,
  ...
}:
{
  imports = [ ../../../slop/zed ];

  programs.zed-editor = {
    installRemoteServer = true;
    package = pkgs.zed-editor;

    extensions = [
      "docker-compose"
      "dockerfile"
      "emmet"
      "git-firefly"
      "github-actions"
      "graphql"
      "nu"
      "sql"
    ];

    userKeymaps = [
      {
        context = "Workspace";
        bindings."ctrl-b" = "workspace::ToggleRightDock";
      }
    ];

    userSettings = lib.trivial.importJSON (euvlokData + "/zed/ashuramaruzxc/settings.json") // {
      lsp.eslint.binary = {
        path = lib.meta.getExe' pkgs.unstable.vscode-langservers-extracted "vscode-eslint-language-server";
        arguments = [ "--stdio" ];
      };
      lsp.lua-language-server.settings.Lua.telemetry.enable = false;
    };
  };
}
