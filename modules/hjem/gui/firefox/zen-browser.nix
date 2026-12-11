{ euvlokInputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.zen-browser;
  packages = import euvlokInputs.zen-browser { inherit pkgs; };
  sources = lib.trivial.importJSON "${euvlokInputs.zen-browser}/sources.json";
  wrapZen = import "${euvlokInputs.zen-browser}/wrap-zen.nix" pkgs.wrapFirefox;
in
{

  config = lib.modules.mkIf cfg.enable {
    programs.zen-browser = {
      # Gecko reads policies beside its unwrapped executable on Linux
      # macOS keeps the signed bundle and uses the defaults domain
      package = lib.modules.mkDefault (
        if pkgs.stdenv.hostPlatform.isDarwin then
          packages.twilight-unwrapped
        else
          wrapZen
            (packages.twilight-unwrapped.overrideAttrs (old: {
              postInstall = (old.postInstall or "") + ''
                policyPath="$out/lib/${packages.twilight-unwrapped.libName}/distribution/policies.json"
                rm -f "$policyPath"
                ln -s ${config.euvlok.home.firefox.zen-browser.policiesFile} "$policyPath"
              '';
            }))
            {
              nativeMessagingHosts = lib.attrValues cfg.nativeMessagingHosts;
            }
      );
      policies.SecurityDevices = lib.modules.mkIf pkgs.stdenv.hostPlatform.isLinux {
        "System Trust" = "${pkgs.p11-kit}/lib/pkcs11/p11-kit-trust.so";
      };
      release = lib.modules.mkDefault (
        cfg.package.firefoxVersion
          or (cfg.package.unwrapped.firefoxVersion or sources.variants.twilight.x86_64-linux.firefoxVersion)
      );
    };

  };
}
