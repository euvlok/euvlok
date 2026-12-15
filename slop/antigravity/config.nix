{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.antigravity-cli;
  json = pkgs.formats.json { };
  mergeSettings = import ../mutable-settings.nix { inherit lib pkgs; };
  servers = lib.attrsets.recursiveUpdate (cfg.settings.mcpServers or { }) cfg.mcpServers;
  settings = lib.attrsets.recursiveUpdate (lib.attrsets.optionalAttrs (cfg.permissions != null) {
    inherit (cfg) permissions;
  }) (lib.attrsets.removeAttrs cfg.settings [ "mcpServers" ]);
  managed = lib.attrsets.optionalAttrs (settings != { }) {
    ".gemini/antigravity-cli/settings.json" = {
      value = settings;
    };
  };
  skillsDir = ".gemini/config/skills";
in
{
  options.programs.antigravity-cli = {
    enable = lib.options.mkEnableOption "Antigravity CLI";
    package = lib.options.mkPackageOption pkgs "antigravity-cli" { nullable = true; };
    enableMcpIntegration = lib.options.mkEnableOption "shared MCP servers in Antigravity";
    mutableSettings = lib.options.mkOption {
      type = lib.types.bool;
      default = false;
    };
    settings = lib.options.mkOption {
      inherit (json) type;
      default = { };
    };
    mcpServers = lib.options.mkOption {
      type = lib.types.attrsOf json.type;
      default = { };
    };
    permissions = lib.options.mkOption {
      type = lib.types.nullOr (lib.types.attrsOf (lib.types.listOf lib.types.str));
      default = null;
    };
    skills = lib.options.mkOption {
      type = lib.types.attrsOf lib.types.path;
      default = { };
    };
    commands = lib.options.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            description = lib.options.mkOption { type = lib.types.str; };
            prompt = lib.options.mkOption { type = lib.types.lines; };
          };
        }
      );
      default = { };
    };
  };

  config = lib.modules.mkIf cfg.enable {
    packages = lib.lists.optional (cfg.package != null) cfg.package;
    programs.antigravity = {
      enable = true;
      enableMcpIntegration = lib.modules.mkIf cfg.enableMcpIntegration true;
      mcpServers = lib.modules.mkIf (servers != { }) servers;
      skills = lib.modules.mkIf (cfg.skills != { }) cfg.skills;
    };
    euvlok.home.activation = lib.modules.mkIf cfg.mutableSettings (
      lib.strings.concatLines (
        lib.attrsets.mapAttrsToList (
          name: args: mergeSettings (args // { path = "${config.directory}/${name}"; })
        ) managed
      )
    );
    files =
      lib.attrsets.optionalAttrs (!cfg.mutableSettings) (
        lib.attrsets.mapAttrs (name: file: {
          source = json.generate (baseNameOf name) file.value;
        }) managed
      )
      // lib.attrsets.mapAttrs' (
        name: command:
        let
          skill = lib.strings.replaceStrings [ "/" ] [ ":" ] name;
        in
        lib.attrsets.nameValuePair "${skillsDir}/${skill}/SKILL.md" {
          text = ''
            ---
            name: ${skill}
            description: ${command.description}
            ---

            ${command.prompt}
          '';
        }
      ) cfg.commands;
  };
}
