{
  catppuccinModule,
  coreModule,
  hjemModule,
  personalModule,
  serverModule,
  serverPersonalModule,
  sharedModule,
}:
{ config, lib, ... }:
let
  common = {
    rum.environment.hideWarning = true;
    rum.programs.fastfetch.enable = true;
    programs.nh.enable = true;
    euvlok.home.mitos.enable = true;
    rum.programs.yazi.enable = true;
    sops.defaultSopsFile = ../../../../secrets/ashuramaruzxc/unsigned-int64.yaml;
  };
  serverImports = [
    serverModule
    serverPersonalModule
    common
    ../shared/home/aliases.nix
  ];
in
{
  imports = [ hjemModule ];
  # Load the environment for accounts that keep their own Zsh configuration
  programs.zsh.loginShellInit = ''
    case "$USER" in
      ${lib.strings.concatMapStringsSep "\n"
        (user: ''
          ${user}) source ${config.hjem.users.${user}.euvlok.home.shell.session} ;;
        '')
        [
          "ashuramaru"
          "minecraft"
        ]
      }
    esac
  '';
  hjem.extraModules = [ coreModule ];
  hjem.users = {
    root = {
      imports = serverImports;
      programs.bash.enable = true;
      rum.programs.direnv.enable = true;
      rum.programs.fzf.enable = true;
      rum.programs.zsh.enable = true;
    };
    minecraft.imports = serverImports;
    ashuramaru = {
      imports = [
        sharedModule
        personalModule
        catppuccinModule
        common
        ../shared/home/aliases.nix
      ];
      rum.programs.ghostty.enable = true;
      euvlok.catppuccinGtk = {
        enable = true;
        inherit (config.catppuccin) accent flavor;
        size = "standard";
        rimless = true;
      };
    };
  };
}
