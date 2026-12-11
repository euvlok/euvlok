{ lib, pkgs }:
{
  action-validator.enable = true;
  actionlint.enable = true;
  deadnix = {
    enable = true;
    excludes = [
      "^hosts/hjem/ashuramaruzxc/firefox/extensions\\.nix$"
      "^modules/hjem/gui/firefox/extensions\\.nix$"
    ];
    settings.noLambdaPatternNames = true;
  };
  nixfmt = {
    enable = true;
    package = pkgs.nixfmt;
  };
  rumdl = {
    enable = true;
    settings.configuration.global.disable = [
      "MD013"
      "MD033"
    ];
  };
  shellcheck.enable = true;
  shfmt = {
    enable = true;
    files = "^hosts/hjem/ashuramaruzxc/scripts/.*\\.sh$";
    entry = "${lib.meta.getExe pkgs.shfmt} -d -i 2 -ci -bn";
  };
  statix.enable = true;
  yamllint = {
    enable = true;
    files = "^\\.github/";
  };
  zizmor = {
    enable = true;
    args = [
      "--offline"
      "--persona=pedantic"
    ];
    files = "^\\.github/(actions|workflows)/";
  };
}
