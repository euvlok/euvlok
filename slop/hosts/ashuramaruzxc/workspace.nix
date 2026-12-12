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
  themeData = "https://raw.githubusercontent.com/can1357/oh-my-pi/1260b67459232c47a4bfacc979d95c929f6e3525/packages/tui/src/theme/data";
  catppuccinEnabled = config.catppuccin.enable or false;
  darkFlavor =
    if (config.catppuccin.flavor or "mocha") == "latte" then
      "frappe"
    else
      (config.catppuccin.flavor or "mocha");
  catppuccinAccent = config.catppuccin.accent or "mauve";
  ompThemes =
    pkgs.runCommandLocal "omp-text-themes"
      {
        nativeBuildInputs = [ pkgs.jq ];
        defaults = pkgs.fetchurl {
          url = "${themeData}/defaults.json";
          hash = "sha256-YEUITCrXIyaT+82sk/tyz+bv4CZj/hV4XXwrCoLxMUM=";
        };
        symbols = pkgs.fetchurl {
          url = "${themeData}/symbols.json";
          hash = "sha256-nv8xaSUrL3RVuFm+UKENBUoEoQU7ChoUd4gZOXYgwO4=";
        };
      }
      ''
        mkdir "$out"
        jq '
          . as $data |
          .presets.ascii | with_entries(
            if (.key | startswith("cmd.")) or .key == "icon.extensionSkill" then
              .value = ""
            else
              select((.key | startswith("icon.compact.")) or
                ($data.presets.unicode[.key] // "" | test("\\p{Extended_Pictographic}|\\p{Emoji_Presentation}")))
            end
          ) + $data.fallbacks
        ' "$symbols" > overrides.json
        ${
          if catppuccinEnabled then
            ''
              jq --arg flavor ${lib.strings.escapeShellArg darkFlavor} '
                .[$flavor].colors | map_values(.hex)
              ' "${config.catppuccin.sources.palette}/palette.json" > palette.json
              jq \
                --arg accent ${lib.strings.escapeShellArg catppuccinAccent} \
                --slurpfile glyphs overrides.json \
                --slurpfile vars palette.json '
                .["dark-catppuccin"]
                | .name = "text-dark"
                | .vars = (.vars + $vars[0])
                | .colors += {
                    accent: $accent,
                    borderAccent: $accent,
                    customMessageLabel: $accent,
                    thinkingHigh: $accent,
                    statusLineSubagents: $accent,
                    customMessageBg: "mantle",
                    toolPendingBg: "mantle",
                    toolErrorBg: "mantle"
                  }
                | .symbols.overrides = $glyphs[0]
              ' "$defaults" > "$out/text-dark.json"
            ''
          else
            ''
              jq --slurpfile glyphs overrides.json '
                .["dark-terminal"] | .name = "text-dark" | .symbols.overrides = $glyphs[0]
              ' "$defaults" > "$out/text-dark.json"
            ''
        }
        jq --slurpfile glyphs overrides.json '
          .["light-catppuccin"] | .name = "text-light" | .symbols.overrides = $glyphs[0]
        ' "$defaults" > "$out/text-light.json"
      '';
  inherit (pkgs.stdenv.hostPlatform) isDarwin isLinux;
  settings = import "${ai}/config/settings/settings.nix" {
    inherit lib;
    ghidra = ghidra-suite;
    overrides.".omp/agent/config.yml" = {
      theme = {
        dark = "text-dark";
        light = "text-light";
      };
      symbolPreset = "unicode";
      emojiAutocomplete = false;
      title.icons = "boring";
      statusLine.sessionAccent = true;
      composer = {
        shape = "claude";
        tokenRate = true;
        providerIcon = true;
      };
      tui = {
        reactions = false;
        screen = "fullscreen";
        codeFrame = true;
        titleSpinner = "pulse";
        imeSafeCursor = isDarwin;
      };
      terminal.showProgress = true;
      display = {
        subagentLivePreview = true;
        showTokenUsage = true;
        showTurnTime = true;
        cacheMissMarker = true;
      };
      input = {
        confirmExit = "double";
        confirmClear = "double";
      };
      error.notify = "on";
      startup.checkUpdate = false;
      stt.enabled = true;
      modelRoles = {
        smol = "google-ai-ultra/gemini-3.5-flash-lite";
        slow = "openai-codex/gpt-6.2-sol";
      };
      retry = {
        usageAwareFallback = true;
        fallbackChains = {
          default = [
            "google-ai-ultra/gemini-4-neon"
            "openai-codex/gpt-6.2-sol"
          ];
          slow = [
            "google-ai-ultra/gemini-4-neon"
            "openai-codex/gpt-6.1-sol"
          ];
          smol = [ "mistral/deepseek-v4-1-flash-1017" ];
        };
      };
      providers.openaiLiveSteering = true;
      edit = {
        mode = "magic";
        autoRepair.enabled = true;
      };
      read.renderMarkdown = true;
      lsp = {
        diagnosticsOnEdit = true;
        formatOnWrite = true;
      };
      bash.gitGuard = true;
      bashInterceptor.enabled = true;
      task = {
        showResolvedModelBadge = true;
        autoParallel = "suggest";
        enableEffort = true;
        isolation.enabled = true;
      };
      astGrep.enabled = true;
      checkpoint.enabled = true;
      github.enabled = true;
      vault.enabled = isLinux;
    }
    // lib.attrsets.optionalAttrs isDarwin {
      spelling.autocomplete = "apple";
    };
  };
  ompConfig = settings.".omp/agent/config.yml".settings // {
    # Preserve interactive `/model` selections across Nix activations
    modelRoles = lib.attrsets.filterAttrs (
      role: _: role != "default"
    ) settings.".omp/agent/config.yml".settings.modelRoles;
  };
  mutableSettings = import ../../mutable-settings.nix { inherit lib pkgs; };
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
        ".omp/agent/themes/text-dark.json".source = "${ompThemes}/text-dark.json";
        ".omp/agent/themes/text-light.json".source = "${ompThemes}/text-light.json";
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
        (merge ".omp/agent/config.yml" ompConfig)
        (merge ".omp/agent/keybindings.yml" settings.".omp/agent/keybindings.yml".settings)
        (merge ".omp/agent/mcp.json" omp.mcp)
      ];
    })
    (lib.attrsets.optionalAttrs isLinux {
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
    (lib.modules.mkIf isDarwin {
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
