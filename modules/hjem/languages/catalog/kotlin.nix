{
  lib,
  pkgs,
  gradleHome,
  ...
}:
{
  sessionVariables = {
    GRADLE_USER_HOME = gradleHome;
  };
  packages = lib.attrsets.attrValues {
    inherit (pkgs.unstable) kotlin kotlin-language-server gradle;
  };
  mitos.languageServers.kotlin-language-server.command = "kotlin-language-server";
  mitos.languages = [
    {
      name = "kotlin";
      auto-format = true;
      language-servers = [ "kotlin-language-server" ];
    }
  ];
  zed.extensions = [ "kotlin" ];
  zed.languages."Kotlin" = {
    language_servers = [ "kotlin-language-server" ];
    formatter = "language_server";
  };
  zed.lsp.kotlin-language-server.binary.path = lib.meta.getExe pkgs.unstable.kotlin-language-server;
}
