{
  lib,
  config,
  pkgs,
  ...
}:
{
  nix-homebrew.taps."notprotonnot/homebrew-notproton" = pkgs.fetchFromGitHub {
    owner = "NotProtonNot";
    repo = "homebrew-notproton";
    rev = "4f279a1c992ca198b5ccc5d2d468d69fa722dd00";
    hash = "sha256-LO2VpjyXHkpZiPFITeg6t9KB+hiZrdl7d5IHiQx17fo=";
  };

  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = true;
      upgrade = true;
      cleanup = "uninstall";
    };
    caskArgs = {
      appdir = "/Applications";
      require_sha = false;
    };
    casks = [
      ### --- Socials --- ###
      "deltachat"
      "element" # halo based department?
      # "deltachat"
      ### --- Socials
      "cemu"
      "ppsspp-emulator"
      ### --- Gayming --- ###
      "dolphin"
      "notprotonnot/notproton/notproton"
      "steam" # Gayming
      "wine@devel"
      ### --- Gayming --- ###
      ### --- Graphics --- ###
      "affinity-designer" # Proffessional soyjak designer program
      "affinity-photo" # Proffessional soyjak drawing program
      "blender"
      "kdenlive"
      "krita"
      "obs"
      ### --- Graphics --- ###
      ### --- Utilities --- ###
      "alt-tab"
      "forklift"
      "gstreamer-development"
      "gstreamer-runtime"
      "nextcloud-vfs"
      "stats"
      "windows-app"
      "yubico-authenticator"
      ### --- Utilities --- ###
      # Bro i need working widevine 😭
      "brave-browser"
    ];
    taps = lib.attrsets.attrNames config.nix-homebrew.taps;
  };
}
