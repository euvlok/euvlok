{
  lib,
  config,
  euvlokData,
  pkgs,
  ...
}:
{
  options.euvlok.home.zed-editor.enable = lib.options.mkEnableOption "Zed Editor";

  config = lib.modules.mkIf config.euvlok.home.zed-editor.enable {
    programs.zed-editor.enable = true;

    xdg.mimeApps = lib.modules.mkIf pkgs.stdenv.hostPlatform.isLinux {
      enable = true;
      defaultApplications = {
        "text/plain" = lib.modules.mkDefault "dev.zed.Zed.desktop";
        "application/x-zerosize" = lib.modules.mkDefault "dev.zed.Zed.desktop";
      };
    };

    home.activation.setZedDefaultEditor = lib.modules.mkIf pkgs.stdenv.hostPlatform.isDarwin (
      let
        inherit (config.targets.darwin) copyApps linkApps;
        appDirectory =
          if copyApps.enable then
            "${config.home.homeDirectory}/${copyApps.directory}"
          else if linkApps.enable then
            "${config.home.homeDirectory}/${linkApps.directory}"
          else
            "${config.programs.zed-editor.package}/Applications";
        lsregister = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister";
        duti = lib.meta.getExe pkgs.duti;
      in
      lib.hm.dag.entryAfter [ "linkGeneration" "copyApps" ] ''
        run ${lsregister} -f ${lib.strings.escapeShellArg "${appDirectory}/Zed.app"}
        run ${duti} -s dev.zed.Zed public.plain-text editor
        run ${duti} -s dev.zed.Zed public.source-code editor
      ''
    );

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
