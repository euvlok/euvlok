{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.ssh;
  agent = config.services.ssh-agent;
  inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux;
  scalar = lib.types.oneOf [
    lib.types.str
    lib.types.int
    lib.types.bool
  ];
  directives = lib.generators.toKeyValue {
    indent = "  ";
    listsAsDuplicateKeys = true;
    mkKeyValue =
      key: value: "${key} ${if lib.trivial.isBool value then lib.boolToYesNo value else toString value}";
  };
  hostBlock =
    name:
    (if lib.hasPrefix "Match " name || lib.hasPrefix "Host " name then name else "Host ${name}")
    + "\n"
    + directives cfg.settings.${name};
  # SSH uses the first matching setting, so defaults must be last
  names = lib.remove "*" (builtins.attrNames cfg.settings) ++ lib.optional (cfg.settings ? "*") "*";
  socket =
    if isDarwin then
      "$(${lib.getExe pkgs.getconf} DARWIN_USER_TEMP_DIR)/ssh-agent"
    else
      "$XDG_RUNTIME_DIR/ssh-agent";
  binary = lib.getExe' cfg.package "ssh-agent";
  # Keep the existing service identity and socket across the migration
  label = "org.nix-community.home.ssh-agent";
  plist = "Library/LaunchAgents/${label}.plist";
  launchAgent = pkgs.writeText "${label}.plist" (
    lib.generators.toPlist { escape = true; } {
      Label = label;
      ProgramArguments = [
        (lib.getExe pkgs.bash)
        "-c"
        ''exec ${binary} -D -a "${socket}"''
      ];
      RunAtLoad = true;
      KeepAlive = {
        Crashed = true;
        SuccessfulExit = false;
      };
      ProcessType = "Background";
    }
  );
in
{
  imports = [ ../core.nix ];
  options = {
    programs.ssh = {
      enable = lib.mkEnableOption "OpenSSH" // {
        default = true;
      };
      package = lib.mkPackageOption pkgs "openssh_hpn" { };
      settings = lib.mkOption {
        type = lib.types.attrsOf (lib.types.attrsOf (lib.types.either scalar (lib.types.listOf scalar)));
        default = { };
      };
    };
    services.ssh-agent = {
      enable = lib.mkEnableOption "the user SSH agent";
      init = lib.mkOption {
        readOnly = true;
        type = lib.types.str;
        default = ''export SSH_AUTH_SOCK="${socket}"'';
      };
    };
  };
  config = lib.mkMerge [
    (lib.mkIf cfg.enable {
      packages = [ cfg.package ];
      programs.ssh.settings."*".AddKeysToAgent = "yes";
      files.".ssh/config".text = lib.concatMapStringsSep "\n" hostBlock names;
    })
    (lib.optionalAttrs isLinux {
      systemd.services.ssh-agent = lib.mkIf agent.enable {
        description = "SSH authentication agent";
        wantedBy = [ "default.target" ];
        serviceConfig = {
          ExecStart = "${binary} -D -a %t/ssh-agent";
          SuccessExitStatus = 2;
        };
      };
    })
    (lib.mkIf (agent.enable && isDarwin) {
      files.${plist} = {
        type = "copy";
        source = launchAgent;
        permissions = "0644";
      };
      euvlok.home.activation = ''
        (
          domain="gui/$(/usr/bin/id -u)"
          /bin/launchctl print "$domain" >/dev/null 2>&1 || exit 0
          state=${lib.escapeShellArg "${config.xdg.state.directory}/ssh-agent-launchd"}
          if /bin/launchctl print "$domain/${label}" >/dev/null 2>&1; then
            [ "$(/usr/bin/readlink "$state")" != '${launchAgent}' ] || exit 0
            /bin/launchctl bootout "$domain/${label}"
          fi
          /bin/launchctl bootstrap "$domain" "$HOME/${plist}"
          mkdir -p -- "$(dirname "$state")"
          ln -sfn '${launchAgent}' "$state"
        )
      '';
    })
  ];
}
