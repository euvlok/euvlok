{
  lib,
  config,
  euvlokData,
  pkgs,
  ...
}:
{
  imports = [ ./zed-config.nix ];

  options.euvlok.home.zed-editor.enable = lib.options.mkEnableOption "Zed Editor";

  config = lib.modules.mkIf config.euvlok.home.zed-editor.enable {
    programs.zed-editor.extraPackages = lib.attrsets.attrValues {
      inherit (pkgs.unstable)
        bash-language-server
        markdownlint-cli2
        neocmakelsp
        nil
        nixfmt
        prettier
        shellcheck
        shfmt
        taplo
        typos-lsp
        vscode-langservers-extracted
        yaml-language-server
        ;
    };
    programs.zed-editor.extensions = lib.trivial.importJSON (
      euvlokData + "/zed/shared/extensions.json"
    );
    programs.zed-editor.userSettings =
      lib.attrsets.recursiveUpdate (lib.trivial.importJSON (euvlokData + "/zed/shared/settings.json"))
        {
          lsp = {
            nil.binary.path = lib.meta.getExe pkgs.unstable.nil;

            cmake.binary = {
              path = lib.meta.getExe pkgs.unstable.neocmakelsp;
              arguments = [ "stdio" ];
            };

            bash-language-server.binary = {
              path = lib.meta.getExe pkgs.unstable.bash-language-server;
              arguments = [ "start" ];
            };

            yaml-language-server.binary = {
              path = lib.meta.getExe pkgs.unstable.yaml-language-server;
              arguments = [ "--stdio" ];
            };

            json-language-server.binary = {
              path = lib.meta.getExe' pkgs.unstable.vscode-langservers-extracted "vscode-json-language-server";
              arguments = [ "--stdio" ];
            };

            taplo.binary = {
              path = lib.meta.getExe pkgs.unstable.taplo;
              arguments = [
                "lsp"
                "stdio"
              ];
            };

            typos.binary.path = lib.meta.getExe pkgs.unstable.typos-lsp;
          };
        };
  };
}
