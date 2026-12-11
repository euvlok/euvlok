{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (import ./lib.nix) askSystemCommands askVcsCommands;

  cfg = config.euvlok.home.opencode;
  app = config.programs.opencode;
  json = pkgs.formats.json { };
  # JSON attrsets serialize in lexical order: "*" and "gh *" precede the
  # more specific read-only rules, as required by last-match precedence
  readOnlyGh = lib.attrsets.genAttrs' (lib.attrsets.cartesianProduct {
    resource = [
      "pr"
      "issue"
      "run"
      "repo"
      "release"
    ];
    action = [
      "view"
      "list"
    ];
  }) ({ resource, action }: lib.attrsets.nameValuePair "gh ${resource} ${action}*" "allow");
  askBash =
    lib.lists.concatMap (command: [
      command
      "${command} *"
    ]) (askSystemCommands ++ [ "gh" ])
    ++ lib.lists.map (command: "${command}*") askVcsCommands;
in
{
  options.euvlok.home.opencode.enable = lib.options.mkEnableOption "OpenCode";
  options.programs.opencode = {
    enable = lib.mkEnableOption "OpenCode";
    package = lib.mkPackageOption pkgs "opencode" { };
    settings = lib.mkOption {
      inherit (json) type;
      default = { };
    };
    tui = lib.mkOption {
      inherit (json) type;
      default = { };
    };
    cli = lib.mkOption {
      inherit (json) type;
      default = { };
    };
  };

  config = {
    packages = lib.mkIf app.enable [ app.package ];
    xdg.config.files = lib.mkIf app.enable {
      "opencode/opencode.json" = lib.mkIf (app.settings != { }) {
        text = builtins.toJSON ({ "$schema" = "https://opencode.ai/config.json"; } // app.settings);
      };
      "opencode/tui.json" = lib.mkIf (app.tui != { }) {
        text = builtins.toJSON ({ "$schema" = "https://opencode.ai/tui.json"; } // app.tui);
      };
      "opencode/cli.json" = lib.mkIf (app.cli != { }) {
        text = builtins.toJSON ({ "$schema" = "https://opencode.ai/v2/cli.json"; } // app.cli);
      };
    };
    programs.opencode = lib.mkIf cfg.enable {
      enable = true;
      package = lib.modules.mkDefault pkgs.unstable.opencode;
      settings = {
        share = "disabled";
        autoupdate = false;
        snapshot = true;
        references.opencode = {
          repository = "anomalyco/opencode";
          description = "Use for current OpenCode implementation, configuration, SDK, and documentation details; compare behavior with the installed release.";
        };
        watcher.ignore = lib.lists.map (directory: "**/${directory}/**") [
          ".git"
          ".jj"
          ".cache"
          ".ansible"
          ".venv"
          ".ruby-lsp"
          ".gradle"
          "node_modules"
          "__pycache__"
          "*.egg-info"
          ".zig-cache"
          "zig-cache"
          "zig-pkg"
          "zig-out"
          "target"
          "build"
          "build-*"
          "builddir"
          ".build"
          "dist"
          "result"
          "tmp"
          ".bluebuild-scripts_*"
        ];
        tool_output = {
          max_lines = 600;
          max_bytes = 32 * 1024;
        };
        compaction.prune = true;
        permission = {
          "*" = "allow";
          read = {
            "*" = "allow";
          }
          // lib.attrsets.genAttrs [
            "*.env"
            "*.env.*"
            "~/.ssh/**"
            "~/.config/gh/**"
            "~/.local/share/opencode/auth.json"
            "~/.config/opencode/auth.json"
          ] (_: "deny");
          external_directory."*" = "allow";
          bash = {
            "*" = "allow";
          }
          // lib.attrsets.genAttrs askBash (_: "ask")
          // readOnlyGh;
        };
      };
      tui = {
        keybinds = {
          session_copy = "ctrl+t";
          variant_cycle = "ctrl+shift+t";
        };
        attention = {
          enabled = true;
          notifications = true;
          sound = true;
          volume = 0.4;
          sound_pack = "opencode.default";
        };
      };
    };
  };
}
