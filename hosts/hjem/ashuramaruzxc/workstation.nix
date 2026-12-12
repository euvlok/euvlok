{
  lib,
  pkgs,
  ...
}:
{
  files.".mozilla/native-messaging-hosts".type = "directory";
  xdg.config.files."net.imput.helium/NativeMessagingHosts".type = "directory";

  packages = [ pkgs.rbw ];
  xdg.config.files."rbw/config.json".text = builtins.toJSON {
    email = "ashuramaru@tenjin-dk.com";
    base_url = "https://bitwarden.tenjin-dk.com";
    lock_timeout = 300;
    pinentry = lib.meta.getExe pkgs.pinentry-qt;
  };
  rum.programs.ghostty = {
    enable = true;
    settings = {
      window-height = 40;
      window-width = 140;
    };
  };
  programs.btop.enable = true;

  rum.programs.fastfetch.enable = true;
  rum.programs.mpv.enable = true;
  programs.nh.enable = true;
  rum.programs.zsh.enable = true;
  euvlok.home = {
    firefox = {
      zen-browser.enable = true;
      defaultSearchEngine = "kagi";
    };
    mitos.enable = true;
    languages = {
      cpp.enable = true;
      csharp = {
        enable = true;
        version = "11";
      };
      fsharp = {
        enable = true;
        version = "11";
      };
      go.enable = true;
      haskell.enable = true;
      java = {
        enable = true;
        version = "25";
      };
      javascript.enable = true;
      kotlin.enable = true;
      lisp.enable = true;
      lua.enable = true;
      perl.enable = true;
      php.enable = true;
      python.enable = true;
      ruby.enable = true;
      rust.enable = true;
      scala.enable = true;
    };
  };
}
