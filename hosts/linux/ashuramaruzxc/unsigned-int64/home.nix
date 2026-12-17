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

  # Decrypt only the Forgejo fonts token at the system level so ashuramaru on
  # this server does not need a user age private key in home
  sops.secrets."forgejo/fonts_token" = {
    sopsFile = ../../../../secrets/ashuramaruzxc/shared.yaml;
    owner = config.users.users.ashuramaru.name;
    group = config.users.users.ashuramaru.group;
    mode = "0400";
  };
  # Load the environment for accounts that keep their own Zsh configuration
  programs.zsh.loginShellInit = ''
    case "$USER" in
      ${lib.strings.concatMapStringsSep "\n" (user: ''
        ${user}) source ${config.hjem.users.${user}.euvlok.home.shell.session} ;;
      '') [ "ashuramaru" ]}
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
    ashuramaru = {
      imports = [
        sharedModule
        personalModule
        catppuccinModule
        common
        ../shared/home/aliases.nix
      ];
      rum.programs.ghostty.enable = true;
      euvlok.home.fonts.tokenFile = config.sops.secrets."forgejo/fonts_token".path;
      xdg.config.files."krdpserverrc" = {
        clobber = true;
        text = ''
          [General]
          AdaptiveQuality=true
          AutogenerateCertificates=false
          Autostart=true
          ExclusiveMode=true
          ListenPort=3389
          Quality=95
          SystemUserEnabled=true
        '';
      };
      euvlok.catppuccinGtk = {
        enable = true;
        inherit (config.catppuccin) accent flavor;
        size = "standard";
        rimless = true;
      };
    };
  };
}
