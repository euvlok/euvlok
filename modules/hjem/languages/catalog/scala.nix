{
  lib,
  pkgs,
  cacheHome,
  ...
}:
{
  sessionVariables = {
    COURSIER_CACHE = "${cacheHome}/coursier";
  };
  packages = lib.attrsets.attrValues {
    inherit (pkgs.unstable)
      scala
      sbt
      metals
      scalafmt
      ;
  };
  mitos.languageServers.metals.command = "metals";
  mitos.languages = [
    {
      name = "scala";
      auto-format = true;
      language-servers = [ "metals" ];
    }
  ];
  zed.extensions = [ "scala" ];
  zed.languages."Scala" = {
    language_servers = [ "metals" ];
    formatter = "language_server";
  };
  zed.lsp.metals.binary.path = lib.meta.getExe pkgs.unstable.metals;
}
