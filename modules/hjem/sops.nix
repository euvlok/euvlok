{ euvlokInputs }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.sops;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  secretsDir = "${config.xdg.config.directory}/sops-nix/secrets";
  installer =
    lib.meta.getExe' (pkgs.callPackage euvlokInputs.sops-nix { }).sops-install-secrets
      "sops-install-secrets";
  manifest = pkgs.writeTextFile {
    name = "sops-${config.user}-manifest.json";
    text = lib.strings.toJSON {
      userMode = true;
      secrets = lib.attrsets.attrValues cfg.secrets;
      symlinkPath = secretsDir;
      secretsMountPoint = "%r/secrets.d";
      ageKeyFile = cfg.age.keyFile;
      keepGenerations = 1;
      logging = {
        keyImport = true;
        secretChanges = true;
      };
    };
    checkPhase = ''${installer} -check-mode=sopsfile "$out"'';
  };
  install =
    if cfg.age.plugins == [ ] then
      "${installer} -ignore-passwd ${manifest}"
    else
      lib.meta.getExe (
        pkgs.writeShellApplication {
          name = "sops-install-secrets-${config.user}";
          runtimeInputs = cfg.age.plugins;
          text = ''
            exec ${installer} -ignore-passwd ${manifest}
          '';
        }
      );
in
{
  imports = [ ./core.nix ];
  options.sops = {
    defaultSopsFile = lib.options.mkOption { type = lib.types.path; };
    age.keyFile = lib.options.mkOption {
      type = lib.types.addCheck lib.types.str (
        path: lib.strings.hasPrefix "/" path && !lib.path.hasStorePathPrefix (/. + path)
      );
      default =
        if darwin then
          "${config.directory}/Library/Application Support/sops/age/keys.txt"
        else
          "${config.xdg.config.directory}/sops/age/keys.txt";
      description = "Absolute runtime path to this user's private age key.";
    };
    age.plugins = lib.options.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
      description = "Age plugin packages added to PATH when decrypting this user's secrets.";
    };
    secrets = lib.options.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule (
          { name, ... }: {
            options = {
              name = lib.options.mkOption {
                type = lib.types.str;
                default = name;
              };
              key = lib.options.mkOption {
                type = lib.types.str;
                default = name;
              };
              path = lib.options.mkOption {
                type = lib.types.str;
                default = "${secretsDir}/${name}";
              };
              mode = lib.options.mkOption {
                type = lib.types.str;
                default = "0400";
              };
              format = lib.options.mkOption {
                type = lib.types.enum [
                  "yaml"
                  "json"
                  "dotenv"
                  "ini"
                  "binary"
                ];
                default = "yaml";
              };
              sopsFile = lib.options.mkOption {
                type = lib.types.path;
                default = cfg.defaultSopsFile;
              };
            };
          }
        )
      );
      default = { };
    };
  };
  config = lib.modules.mkIf (cfg.secrets != { }) (
    if darwin then
      {
        euvlok.home.activation = lib.modules.mkBefore install;
      }
    else
      {
        systemd.services.sops-nix = {
          description = "Decrypt this user's SOPS secrets";
          wantedBy = [ "default.target" ];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = install;
          };
        };
        euvlok.home.activation = lib.modules.mkBefore ''
          runtime="/run/user/$(id -u)"
          if [[ -S "$runtime/bus" ]]; then
            XDG_RUNTIME_DIR="$runtime" ${lib.meta.getExe' pkgs.systemd "systemctl"} --user daemon-reload
            XDG_RUNTIME_DIR="$runtime" ${lib.meta.getExe' pkgs.systemd "systemctl"} --user restart sops-nix.service
          fi
        '';
      }
  );
}
