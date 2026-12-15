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
  neon = "google-ai-ultra/gemini-4-neon";
  astra = "openai-codex/gpt-6.3-astra";
  deepSeekId = "deepseek-v4.1-flash-1214";
  deepSeek = "openrouter/deepseek/${deepSeekId}";
  deepSeekLow = "${deepSeek}:low";
  deepSeekMax = "${deepSeek}:max";
  sharedUtilityRoles = {
    smol = deepSeekMax;
    commit = deepSeekLow;
    tiny = deepSeekLow;
    widget = deepSeekLow;
    judge = "openrouter/typesafe/jev-1.14";
    web = "google-ai-ultra/gemini-3.5-flash-lite";
    image = "openai-codex/gpt-image-2";
  }
  // lib.attrsets.optionalAttrs isDarwin {
    dictation = "local/fluid-speech-pro";
    speech = "local/phonon-31m";
  };
  modelPresets = {
    balanced = {
      defaultThinkingLevel = "high";
      modelRoles = sharedUtilityRoles // {
        default = "${neon}:high";
        task = "${neon}:high";
        slow = "${astra}:xhigh";
        plan = "${astra}:high";
        advisor = "${astra}:high";
        vision = "${neon}:high";
      };
    };
    deep = {
      defaultThinkingLevel = "xhigh";
      modelRoles = sharedUtilityRoles // {
        default = "${astra}:xhigh";
        task = "${neon}:xhigh";
        slow = "${astra}:xhigh";
        plan = "${neon}:xhigh";
        advisor = "${neon}:high";
        vision = "${astra}:xhigh";
      };
    };
    codex = {
      defaultThinkingLevel = "high";
      modelRoles = sharedUtilityRoles // {
        default = "${astra}:high";
        task = "${astra}:high";
        slow = "${astra}:xhigh";
        plan = "${astra}:xhigh";
        advisor = "${neon}:high";
        vision = "${astra}:high";
      };
    };
    frugal = {
      defaultThinkingLevel = "max";
      modelRoles = sharedUtilityRoles // {
        default = deepSeekMax;
        task = deepSeekMax;
        slow = "${neon}:xhigh";
        plan = "${neon}:high";
        advisor = deepSeekMax;
        vision = deepSeekMax;
      };
    };
  };
  chatFallbacks = [
    "${neon}:high"
    "${astra}:high"
    deepSeekMax
  ];
  reasoningFallbacks = [
    "${neon}:xhigh"
    "${astra}:xhigh"
    deepSeekMax
  ];
  utilityFallbacks = [
    "${neon}:low"
    "${astra}:low"
  ];
  readOnlyDocsMcp = [
    "context7"
    "nixos"
    "openaiDeveloperDocs"
  ];
  settings = import "${ai}/config/settings/settings.nix" {
    inherit lib;
    ghidra = ghidra-suite;
    overrides.".omp/agent/mcp.json".mcpServers.forgejo = {
      startup = "manual";
      shutdown = "agent_end";
    };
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
      stt.enabled = isDarwin;
      modelProviderOrder = [
        "google-ai-ultra"
        "openai-codex"
        "openrouter"
        "mistral"
        "local"
      ];
      cycleOrder = [
        "smol"
        "default"
        "slow"
      ];
      inherit modelPresets;
      inherit (modelPresets.balanced) defaultThinkingLevel modelRoles;
      retry = {
        usageAwareFallback = true;
        fallbackChains = {
          default = chatFallbacks;
          slow = reasoningFallbacks;
          plan = reasoningFallbacks;
          task = chatFallbacks;
          smol = [
            "${neon}:high"
            "${astra}:high"
          ];
          advisor = chatFallbacks;
          vision = chatFallbacks;
          commit = utilityFallbacks;
          tiny = utilityFallbacks;
          widget = utilityFallbacks;
          judge = [
            "openrouter/cloudflare/clef-2"
            "openrouter/typesafe/jev-1.13"
          ];
          web = [ "openai-codex/gpt-6-luna" ];
          dictation = lib.lists.optional isDarwin "local/parakeet-tdt-0.6b-v2";
          speech = [ ];
        };
      };
      providers = {
        openaiLiveSteering = true;
        webKeyless = false;
        fetch = "local";
      };
      edit = {
        mode = "magic";
        magic.model = deepSeekLow;
        autoRepair.enabled = true;
      };
      # Clear the saved verifier so search follows the selected judge.
      find.verifyModel = "";
      prewalk = {
        auto = "suggest";
        from = "@slow";
        into = "@smol";
        autoTarget = "@smol";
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
        agentModelOverrides = {
          scout = "@smol";
          sonic = deepSeekLow;
          task = "@task";
          reviewer = "@slow";
          security-reviewer = "@slow";
        };
        agentMcp = {
          scout = readOnlyDocsMcp;
          reviewer = readOnlyDocsMcp;
          security-reviewer = readOnlyDocsMcp;
          sonic = "none";
        };
        maxEffortByModel = {
          ${deepSeekId} = "max";
          "gpt-6-luna" = "high";
          "gpt-6.1-terra" = "xhigh";
          "gemini-3.5-flash-lite" = "medium";
        };
      };
      astGrep.enabled = true;
      checkpoint.enabled = true;
      github.enabled = true;
      vault.enabled = isLinux;
    }
    // lib.attrsets.optionalAttrs isLinux {
      speech.enabled = false;
      speechgen.enabled = false;
    }
    // lib.attrsets.optionalAttrs isDarwin {
      spelling.autocomplete = "apple";
    };
  };
  ompConfig = settings.".omp/agent/config.yml";
  deepSeekProviders = [
    "cloudflare"
    "crusoe"
    "modal"
    "inference-net"
  ];
  ompModels = {
    providers.openrouter.modelOverrides."deepseek/${deepSeekId}".compat.openRouterRouting = {
      only = deepSeekProviders;
      order = deepSeekProviders;
    };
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
        (mutableSettings {
          path = "${config.directory}/.omp/agent/config.yml";
          inherit (ompConfig) format;
          operation = "omp";
          value = ompConfig.settings;
        })
        (merge ".omp/agent/keybindings.yml" settings.".omp/agent/keybindings.yml".settings)
        (merge ".omp/agent/mcp.json" omp.mcp)
        (mutableSettings {
          path = "${config.directory}/.omp/agent/models.yml";
          format = "yaml";
          value = ompModels;
        })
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
