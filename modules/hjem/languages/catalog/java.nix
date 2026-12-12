{
  lib,
  pkgs,
  versionMappings,
  dataHome,
  gradleHome,
  ...
}:
let
  mavenHome = "${dataHome}/maven";
in
{
  sessionVariables = {
    GRADLE_USER_HOME = gradleHome;
    MAVEN_ARGS = "-Dmaven.repo.local=${mavenHome}/repository";
    MAVEN_USER_HOME = mavenHome;
  };
  packages = lib.attrsets.attrValues {
    inherit (pkgs.unstable)
      cfr
      gradle
      jdt-language-server
      maven
      ;
  };
  versionMap = versionMappings.java;
  zed.extensions = [
    "java"
  ];
  zed.languages."Java" = {
    language_servers = [ "jdtls" ];
    formatter = "language_server";
    prettier.allowed = false;
  };
  zed.lsp.jdtls.binary.path = lib.meta.getExe' pkgs.unstable.jdt-language-server "jdtls";
}
