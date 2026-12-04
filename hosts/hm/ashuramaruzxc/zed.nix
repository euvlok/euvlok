{
  config,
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
    ];

    userKeymaps = [
      {
        context = "Workspace";
        bindings."ctrl-b" = "workspace::ToggleRightDock";
      }
    ];

    userSettings = lib.trivial.importJSON (euvlokData + "/zed/ashuramaruzxc/settings.json");
  };
}
