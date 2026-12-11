{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (lib) mkOption types;
  json = (pkgs.formats.json { }).type;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  xdg = lib.removePrefix "${config.directory}/" config.xdg.config.directory;
  variants = {
    firefox = {
      linux = "${xdg}/mozilla/firefox";
      app = "Firefox";
      domain = "org.mozilla.nightlyunofficial";
    };
    floorp = {
      linux = ".floorp";
      app = "Floorp";
    };
    librewolf = {
      linux = ".librewolf";
      app = "LibreWolf";
    };
    zen-browser = {
      linux = "${xdg}/zen";
      app = "Zen";
      domain = "app.zen-browser.zen";
    };
  };
  searchFile = import ./search.nix { inherit lib pkgs; };
  profileType = types.submodule (
    { name, config, ... }: {
      options = {
        id = mkOption {
          type = types.ints.unsigned;
          default = 0;
        };
        path = mkOption {
          type = types.str;
          default = name;
        };
        isDefault = mkOption {
          type = types.bool;
          default = config.id == 0;
        };
        settings = mkOption {
          type = types.attrsOf json;
          default = { };
        };
        userChrome = mkOption {
          type = types.lines;
          default = "";
        };
        userContent = mkOption {
          type = types.lines;
          default = "";
        };
        search = {
          force = mkOption {
            type = types.bool;
            default = false;
          };
          order = mkOption {
            type = types.listOf types.str;
            default = [ ];
          };
          engines = mkOption {
            type = types.attrsOf (types.attrsOf json);
            default = { };
          };
          default = mkOption {
            type = types.nullOr types.str;
            default = null;
          };
          privateDefault = mkOption {
            type = types.nullOr types.str;
            default = null;
          };
        };
      };
      config.settings."toolkit.legacyUserProfileCustomizations.stylesheets" = lib.mkIf (
        config.userChrome != "" || config.userContent != ""
      ) (lib.mkDefault true);
    }
  );
  messaging =
    names: dir:
    lib.mkMerge (
      map (
        name:
        let
          cfg = config.programs.${name};
        in
        lib.mkIf cfg.enable (
          lib.mapAttrs' (
            id: pkg:
            lib.nameValuePair "${dir}/${id}.json" {
              source = "${pkg}/lib/mozilla/native-messaging-hosts/${id}.json";
            }
          ) cfg.nativeMessagingHosts
        )
      ) names
    );
in
{
  options.programs = lib.mapAttrs (
    name: variant:
    let
      cfg = config.programs.${name};
    in
    {
      enable = lib.mkEnableOption variant.app;
      package = mkOption { type = types.package; };
      finalPackage = mkOption {
        type = types.package;
        readOnly = true;
        default = cfg.package;
      };
      configPath = mkOption {
        type = types.str;
        default = if darwin then "Library/Application Support/${variant.app}" else variant.linux;
      };
      profilesPath = mkOption {
        type = types.str;
        readOnly = true;
        default = cfg.configPath + lib.optionalString darwin "/Profiles";
      };
      profiles = mkOption {
        type = types.attrsOf profileType;
        default = { };
      };
      policies = mkOption {
        type = types.attrsOf json;
        default = { };
      };
      release = mkOption {
        type = types.str;
        default = builtins.head (lib.splitString "-" cfg.package.version);
      };
      darwinDefaultsId = mkOption {
        type = types.nullOr types.str;
        default = variant.domain or null;
      };
      nativeMessagingHosts = mkOption {
        type = types.attrsOf types.package;
        default = { };
        description = "Native messaging host packages keyed by manifest ID.";
      };
    }
  ) variants;

  config = lib.mkMerge (
    [
      {
        files = lib.mkMerge [
          (messaging [ "firefox" "floorp" "zen-browser" ] (
            if darwin then
              "Library/Application Support/Mozilla/NativeMessagingHosts"
            else
              ".mozilla/native-messaging-hosts"
          ))
          (messaging [ "librewolf" ] (
            if darwin then
              "Library/Application Support/LibreWolf/NativeMessagingHosts"
            else
              ".librewolf/native-messaging-hosts"
          ))
        ];
      }
    ]
    ++ lib.mapAttrsToList (
      name: variant:
      let
        cfg = config.programs.${name};
        profiles = lib.attrValues cfg.profiles;
        sections = lib.mapAttrs' (
          profileName: p:
          lib.nameValuePair "Profile${toString p.id}" {
            Name = profileName;
            Path = lib.optionalString darwin "Profiles/" + p.path;
            IsRelative = 1;
            Default = if p.isDefault then 1 else 0;
          }
        ) cfg.profiles;
      in
      lib.mkIf cfg.enable {
        packages = [ cfg.finalPackage ];
        assertions = [
          {
            assertion =
              lib.length profiles == lib.length (lib.unique (map (p: p.id) profiles))
              && lib.length (lib.filter (p: p.isDefault) profiles) == 1;
            message = "${name} needs unique profile IDs and exactly one default profile";
          }
        ];
        files = lib.mkMerge (
          [
            {
              "${cfg.configPath}/profiles.ini".text = lib.generators.toINI { } (
                sections
                // {
                  General = {
                    StartWithLastProfile = 1;
                  }
                  // lib.optionalAttrs (!darwin) { Version = 2; };
                }
              );
            }
          ]
          ++ map (
            profile:
            let
              dir = "${cfg.profilesPath}/${profile.path}";
            in
            {
              "${dir}/chrome/userChrome.css" = lib.mkIf (profile.userChrome != "") { text = profile.userChrome; };
              "${dir}/chrome/userContent.css" = lib.mkIf (profile.userContent != "") {
                text = profile.userContent;
              };
              "${dir}/search.json.mozlz4" =
                lib.mkIf
                  (
                    profile.search.engines != { }
                    || profile.search.order != [ ]
                    || profile.search.default != null
                    || profile.search.privateDefault != null
                  )
                  {
                    source = searchFile {
                      inherit profile;
                      inherit (cfg) package;
                      appName = variant.app;
                    };
                    clobber = profile.search.force;
                  };
            }
          ) profiles
        );
      }
    ) variants
  );
}
