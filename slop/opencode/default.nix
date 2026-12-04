{
  pkgs,
  lib,
  config,
  ...
}:
let
  cfg = config.euvlok.home.opencode;
  # OpenCode uses the last matching rule, so place read-only gh rules
  # after the general gh permission
  ghAllow = lib.hm.dag.entryAfter [ "gh *" ] "allow";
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
  }) ({ resource, action }: lib.attrsets.nameValuePair "gh ${resource} ${action}*" ghAllow);
  askBash =
    lib.lists.concatMap
      (command: [
        command
        "${command} *"
      ])
      [
        "sudo"
        "rm"
        "rmdir"
        "unlink"
        "gh"
      ]
    ++ lib.lists.map (command: "${command}*") [
      "git commit"
      "git push"
      "git send-pack"
      "git-push"
      "git-send-pack"
      "git lfs push"
      "jj git push"
      "jj gerrit upload"
      "git reset"
      "git restore"
      "git clean"
      "git checkout"
      "git switch"
      "git rebase"
      "git merge"
      "git cherry-pick"
      "git stash"
    ];
in
{
  options.euvlok.home.opencode.enable = lib.options.mkEnableOption "OpenCode";

  config = lib.modules.mkIf cfg.enable {
    programs.opencode = {
      enable = true;
      package = pkgs.unstable.opencode;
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
