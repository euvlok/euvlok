{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.programs) gh gitui git-credential-oauth;
in
{
  options.programs = {
    gh = {
      enable = lib.mkEnableOption "GitHub CLI";
      settings = lib.mkOption {
        inherit (pkgs.formats.yaml { }) type;
        default = { };
      };
      gitCredentialHelper.enable = lib.mkEnableOption "gh credential helper" // {
        default = true;
      };
    };
    gitui.enable = lib.mkEnableOption "GitUI";
    git-credential-oauth.enable = lib.mkEnableOption "OAuth credential helper";
  };
  config = lib.mkMerge [
    (lib.mkIf gh.enable {
      packages = [ pkgs.gh ];
      xdg.config.files."gh/config.yml".source = (pkgs.formats.yaml { }).generate "gh-config.yml" (
        { version = "1"; } // gh.settings
      );
      rum.programs.git.settings.credential = lib.mkIf gh.gitCredentialHelper.enable (
        lib.genAttrs [ "https://github.com" "https://gist.github.com" ] (_: {
          helper = [
            ""
            "${lib.getExe pkgs.gh} auth git-credential"
          ];
        })
      );
    })
    (lib.mkIf gitui.enable { packages = [ pkgs.gitui ]; })
    (lib.mkIf git-credential-oauth.enable {
      packages = [ pkgs.git-credential-oauth ];
      rum.programs.git.settings.credential.helper = lib.mkAfter [
        "${pkgs.git-credential-oauth}/bin/git-credential-oauth"
      ];
    })
  ];
}
