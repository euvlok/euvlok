{ ai }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.aiTools) ai-tools farstep ghidra-suite;
  ompRoot = "${ai-tools}/lib/ai-tools/apps/omp";
  omp = config.programs.ai.omp;
  settings = import "${ai}/config/settings/settings.nix" {
    inherit lib;
    ghidra = ghidra-suite;
  };
  mutableSettings = import ../../../slop/mutable-settings.nix { inherit lib pkgs; };
  merge =
    file: value:
    mutableSettings {
      path = "${config.directory}/${file}";
      inherit (settings.${file}) format;
      inherit value;
    };
  label = "org.nix-community.home.farstep-desktop";
  agentFile = "Library/LaunchAgents/${label}.plist";
  agent = (pkgs.formats.plist { }).generate "${label}.plist" {
    Label = label;
    ProgramArguments = [
      "/bin/sh"
      "-c"
      "/bin/wait4path /nix/store && exec ${farstep}/share/Farstep.app/Contents/MacOS/Farstep daemon"
    ];
    EnvironmentVariables.FARSTEP_PACKAGE_PATH = "${farstep}";
    RunAtLoad = true;
    KeepAlive = true;
    Umask = 63;
  };
in
{
  options.programs.ai.omp = {
    enable = lib.options.mkEnableOption "the 4evy OMP profile";
    mcp = lib.options.mkOption {
      inherit (pkgs.formats.json { }) type;
      default = { };
      description = "Settings merged into OMP's writable MCP configuration.";
    };
  };

  config = lib.modules.mkMerge [
    {
      programs.ai.omp.enable = true;
      packages = [ farstep ];
      programs.mcp = {
        enable = true;
        servers = lib.attrsets.mapAttrs (_: server: {
          command = lib.meta.getExe farstep;
          args = [
            server.subcommand
            "connect"
          ];
        }) (import "${ai}/config/settings/farstep/farstep.nix");
      };
      euvlok.home.activation = lib.modules.mkBefore ''
        ${lib.meta.getExe farstep} desktop init
      '';
    }
    (lib.modules.mkIf omp.enable {
      programs.ai.omp.mcp = lib.attrsets.mapAttrsRecursive (
        _: lib.modules.mkDefault
      ) settings.".omp/agent/mcp.json".settings;
      packages = [ ai-tools ];
      files = {
        ".omp/agent/lib".source = "${ompRoot}/lib";
        ".omp/agent/commands/commit.md".source = "${ompRoot}/commands/commit.md";
        ".omp/agent/commands/rebase.md".source = "${ompRoot}/commands/rebase.md";
      }
      //
        lib.attrsets.genAttrs'
          [
            "compact"
            "improve"
            "mcp"
            "quick"
            "remote"
            "skylight"
            "thinking"
          ]
          (
            name:
            lib.attrsets.nameValuePair ".omp/agent/extensions/${name}" {
              source = "${ompRoot}/extensions/${name}";
            }
          );
      euvlok.home.activation = lib.strings.concatStringsSep "\n" [
        (merge ".omp/agent/config.yml" settings.".omp/agent/config.yml".settings)
        (merge ".omp/agent/keybindings.yml" settings.".omp/agent/keybindings.yml".settings)
        (merge ".omp/agent/mcp.json" omp.mcp)
      ];
    })
    (lib.attrsets.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      systemd.services.farstep-desktop = {
        description = "Farstep desktop service";
        after = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        wantedBy = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = "${lib.meta.getExe' farstep "farstep-desktop"} daemon";
          UMask = "0077";
          Restart = "on-failure";
          RestartSec = 2;
        };
      };
    })
    (lib.modules.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      files.${agentFile} = {
        type = "copy";
        source = agent;
        permissions = "0444";
      };
      euvlok.home.activation = ''
        (
          domain="gui/$(/usr/bin/id -u)"
          state=${lib.strings.escapeShellArg "${config.xdg.state.directory}/farstep-desktop-agent"}
          if /bin/launchctl print "$domain/${label}" >/dev/null 2>&1; then
            [ "$(/usr/bin/readlink "$state")" != '${agent}' ] || exit 0
            version=$(/usr/bin/sw_vers -productVersion)
            if [ "''${version%%.*}" -ge 26 ]; then
              /bin/launchctl bootout --wait "$domain/${label}"
            else
              /bin/launchctl bootout "$domain/${label}"
              /bin/sleep 1
            fi
          fi
          /bin/launchctl bootstrap "$domain" ${lib.strings.escapeShellArg "${config.directory}/${agentFile}"}
          ${pkgs.coreutils}/bin/mkdir -p "$(/usr/bin/dirname "$state")"
          ${pkgs.coreutils}/bin/ln -sfn '${agent}' "$state"
        )
      '';
    })
  ];
}
