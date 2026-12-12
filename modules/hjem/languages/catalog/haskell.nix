{ lib, pkgs, ... }:
{
  sessionVariables = {
    GHCUP_USE_XDG_DIRS = "1";
    STACK_XDG = "1";
  };
  packages = lib.attrsets.attrValues {
    inherit (pkgs.unstable)
      ghc
      cabal-install
      stack
      haskell-language-server
      hlint
      ormolu
      ;
  };
  mitos.languageServers.haskell-language-server = {
    command = "haskell-language-server-wrapper";
    args = [ "--lsp" ];
  };
  mitos.languages = [
    {
      name = "haskell";
      auto-format = true;
      language-servers = [ "haskell-language-server" ];
    }
  ];
  zed.extensions = [ "haskell" ];
  zed.languages."Haskell" = {
    language_servers = [ "hls" ];
    formatter = "language_server";
  };
  zed.lsp.hls.binary = {
    path = lib.meta.getExe' pkgs.unstable.haskell-language-server "haskell-language-server-wrapper";
    arguments = [ "--lsp" ];
  };
}
