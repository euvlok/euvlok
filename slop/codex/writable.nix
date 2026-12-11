{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.codex;
  toml = pkgs.formats.toml { };
  mergeSettings = import ../mutable-settings.nix { inherit lib pkgs; };
  inherit ((import ./lib.nix) { inherit config lib pkgs; }) servers;
  settings = cfg.settings // lib.optionalAttrs (servers != { }) { mcp_servers = servers; };
  # The desktop app writes profile changes through app-server config/batchWrite
  writable = name: value: {
    relativeTo = cfg.configDir;
    target = name;
    type = "copy";
    source = toml.generate name value;
    permissions = "0600";
    clobber = true;
  };
in
{
  options.programs.codex = {
    enable = lib.mkEnableOption "Codex";
    package = lib.mkPackageOption pkgs "codex" { nullable = true; };
    configDir = lib.mkOption {
      type = lib.types.path;
      default = "${config.directory}/.codex";
      description = "The writable Codex home used by the CLI and desktop integrations.";
    };
    settings = lib.mkOption {
      inherit (toml) type;
      default = { };
    };
    profiles = lib.mkOption {
      type = lib.types.attrsOf toml.type;
      default = { };
    };
    skills = lib.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
    };
    mutableSettings = lib.mkOption {
      type = lib.types.bool;
      default = true;
    };
    enableMcpIntegration = lib.mkEnableOption "shared MCP servers in Codex";
  };

  config = lib.mkIf cfg.enable {
    packages = lib.optional (cfg.package != null) cfg.package;
    files =
      lib.mapAttrs' (
        name: value: lib.nameValuePair "codex/profile/${name}" (writable "${name}.config.toml" value)
      ) cfg.profiles
      // lib.mapAttrs' (
        name: source:
        lib.nameValuePair "codex/skills/${name}" {
          inherit source;
          relativeTo = cfg.configDir;
          target = "skills/${name}";
        }
      ) cfg.skills
      // lib.optionalAttrs (!cfg.mutableSettings && settings != { }) {
        "codex/config.toml" = writable "config.toml" settings;
      };
    euvlok.home.activation = lib.mkIf (cfg.mutableSettings && settings != { }) (
      lib.mkBefore (mergeSettings {
        path = "${cfg.configDir}/config.toml";
        format = "toml";
        operation = "codex";
        value = settings;
      })
    );
  };
}
