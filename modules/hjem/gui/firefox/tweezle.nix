{
  config,
  lib,
  pkgs,
  ...
}:
let
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  platform = if darwin then "macos" else "linux";
  browsers = {
    firefox = "Firefox";
    floorp = "Floorp";
    librewolf = "LibreWolf";
    zen-browser = "Zen Browser (Twilight)";
  };
in
{
  config = lib.mkMerge (
    lib.mapAttrsToList (
      name: appName:
      let
        cfg = config.programs.${name};
        package = cfg.finalPackage;
        variant = if name == "zen-browser" then "zen" else name;
      in
      lib.mkIf cfg.enable {
        programs.tweezle = {
          enable = true;
          configurations = lib.mapAttrs' (
            profileName: profile:
            lib.nameValuePair "${name}-${profileName}" {
              firefox = {
                inherit variant;
                executable_name = "${name}-${profileName}-configured";
                paths.${platform}.profile_dir = "${config.directory}/${cfg.profilesPath}/${profile.path}";
                preferences = lib.mapAttrs (
                  _: value:
                  if builtins.isBool value || builtins.isInt value || builtins.isString value then
                    value
                  else
                    builtins.toJSON value
                ) profile.settings;
              }
              // (
                if darwin then
                  {
                    macos = {
                      app_dir = "${package}/Applications/${package.applicationName or appName}.app";
                      launcher_path = "Contents/MacOS/${variant}";
                    };
                  }
                else
                  {
                    linux = {
                      app_dir = "${package}/bin";
                      launcher_name = baseNameOf (lib.getExe package);
                    };
                  }
              );
            }
          ) cfg.profiles;
        };
      }
    ) browsers
  );
}
