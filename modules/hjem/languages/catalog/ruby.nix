{
  pkgs,
  lib,
  cacheHome,
  configHome,
  dataHome,
  ...
}:
let
  ruby = pkgs.unstable.ruby_4_0;
  gemDirectory = lib.strings.removePrefix "lib/" ruby.libPath;
in
{
  sessionVariables = {
    BUNDLE_USER_CACHE = "${cacheHome}/bundle";
    BUNDLE_USER_CONFIG = "${configHome}/bundle/config";
    BUNDLE_USER_HOME = "${dataHome}/bundle";
    IRBRC = "${configHome}/irb/irbrc";
  };
  binPaths = [
    "${dataHome}/gem/${gemDirectory}/bin"
  ];
  packages = lib.attrsets.attrValues {
    inherit ruby;
    inherit (pkgs.unstable) solargraph rubocop;
    inherit (pkgs.unstable.rubyPackages)
      rails
      ruby-lsp
      ;
  };
  mitos.languageServers = {
    ruby-lsp.command = "ruby-lsp";
    solargraph = {
      command = "solargraph";
      args = [ "stdio" ];
    };
  };
  mitos.languages = [
    {
      name = "ruby";
      auto-format = true;
      language-servers = [
        "ruby-lsp"
        "solargraph"
      ];
    }
  ];
  zed.extensions = [
    "ruby"
    "thrift"
    "haml"
  ];
  zed.languages."Ruby" = {
    language_servers = [ "ruby-lsp" ];
    formatter = "language_server";
  };
}
