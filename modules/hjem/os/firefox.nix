{
  pkgs,
  lib,
  config,
  options,
  osConfig ? null,
  ...
}:
let
  isLinux = pkgs.stdenvNoCC.hostPlatform.isLinux;
  nvidia = osConfig.euvlok.nixos.nvidia.enable or false;
  amd = osConfig.euvlok.nixos.amd.enable or false;
  browsers = lib.lists.filter (name: lib.hasAttrByPath [ "programs" name ] options) [
    "firefox"
    "floorp"
    "librewolf"
    "zen-browser"
  ];

  extraSettings =
    lib.attrsets.optionalAttrs (isLinux && (osConfig.xdg.portal.xdgOpenUsePortal or false)) {
      "widget.use-xdg-desktop-portal.file-picker" = 1;
    }
    // lib.attrsets.optionalAttrs (isLinux && (nvidia || amd)) {
      "media.ffmpeg.vaapi.enabled" = true;
      "media.gpu-process.enabled" = true;
    }
    // lib.attrsets.optionalAttrs (isLinux && nvidia) {
      "media.hardware-video-decoding.force-enabled" = true;
      "media.rdd-ffmpeg.enabled" = true;
    };
in
{
  config = lib.modules.mkMerge (
    map (name: {
      programs.${name}.profiles.default.settings = lib.modules.mkIf (
        isLinux && config.programs.${name}.enable
      ) extraSettings;
    }) browsers
  );
}
