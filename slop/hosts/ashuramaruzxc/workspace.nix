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
  sharedUtilityRoles = {
    commit = "openrouter/deepseek/deepseek-v4.1-flash-1214:low";
    tiny = "openrouter/deepseek/deepseek-v4.1-flash-1214:low";
    widget = "openrouter/deepseek/deepseek-v4.1-flash-1214:low";
    judge = "openrouter/cloudflare/clef2";
  };
  readOnlyDocsMcp = [
    "context7"
    "nixos"
    "openaiDeveloperDocs"
  ];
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
      modelRoles = sharedUtilityRoles // {
        smol = "openrouter/deepseek/deepseek-v4.1-flash-1214:low";
        task = "google-ai-ultra/gemini-4-neon:high";
        slow = "openai-codex/gpt-6.3-astra:high";
        plan = "openai-codex/gpt-6.3-astra:high";
        advisor = "google-ai-ultra/gemini-4-neon:medium";
        vision = "google-ai-ultra/gemini-4-neon:medium";
      };
      modelPresets = {
        balanced = {
          defaultThinkingLevel = "high";
          modelRoles = sharedUtilityRoles // {
            default = "google-ai-ultra/gemini-4-neon:high";
            smol = "openrouter/deepseek/deepseek-v4.1-flash-1214:high";
            task = "google-ai-ultra/gemini-4-neon";
            slow = "openai-codex/gpt-6.3-astra:high";
            plan = "openai-codex/gpt-6.3-astra:high";
            advisor = "google-ai-ultra/gemini-4-neon:medium";
            vision = "google-ai-ultra/gemini-4-neon:medium";
          };
        };
        deep = {
          defaultThinkingLevel = "xhigh";
          modelRoles = sharedUtilityRoles // {
            default = "openai-codex/gpt-6.3-astra:xhigh";
            smol = "openrouter/deepseek/deepseek-v4.1-flash-1214:max";
            task = "google-ai-ultra/gemini-4-neon:xhigh";
            slow = "openai-codex/gpt-6.3-astra:xhigh";
            plan = "google-ai-ultra/gemini-4-neon:xhigh";
            advisor = "google-ai-ultra/gemini-4-neon:high";
            vision = "google-ai-ultra/gemini-4-neon:high";
          };
        };
        codex = {
          defaultThinkingLevel = "high";
          modelRoles = sharedUtilityRoles // {
            default = "openai-codex/gpt-6.3-astra:high";
            smol = "openrouter/deepseek/deepseek-v4.1-flash-1214:high";
            task = "openai-codex/gpt-6.3-astra:high";
            slow = "openai-codex/gpt-6.3-astra:xhigh";
            plan = "openai-codex/gpt-6.3-astra:xhigh";
            advisor = "google-ai-ultra/gemini-4-neon:high";
            vision = "google-ai-ultra/gemini-4-neon:high";
          };
        };
        frugal = {
          defaultThinkingLevel = "high";
          modelRoles = sharedUtilityRoles // {
            default = "openrouter/deepseek/deepseek-v4.1-flash-1214:max";
            smol = "openrouter/deepseek/deepseek-v4.1-flash-1214:low";
            task = "openrouter/deepseek/deepseek-v4.1-flash-1214:max";
            slow = "google-ai-ultra/gemini-4-neon:xhigh";
            plan = "google-ai-ultra/gemini-4-neon:xhigh";
            advisor = "openrouter/deepseek/deepseek-v4.1-flash-1214:max";
            vision = "openrouter/deepseek/deepseek-v4.1-flash-1214:low";
          };
        };
      };
      retry = {
        usageAwareFallback = true;
        fallbackChains = {
          default = [
            "openai-codex/gpt-6.2-sol:high"
            "google-ai-ultra/gemini-4-neon:high"
            "openai-codex/gpt-6.3-astra:high"
            "openrouter/deepseek/deepseek-v4.1-flash-1214:high"
          ];
          slow = [
            "google-ai-ultra/gemini-4-neon:xhigh"
            "google-ai-ultra/gemini-4-carbon:high"
          ];
          plan = [
            "google-ai-ultra/gemini-4-neon:xhigh"
            "google-ai-ultra/gemini-4-carbon:xhigh"
            "openai-codex/gpt-6.3-astra:high"
          ];
          task = [
            "google-ai-ultra/gemini-4-neon:high"
            "openrouter/deepseek/deepseek-v4.1-flash-1214:max"
          ];
          smol = [
            "openrouter/qwen/qwen4-35b-a3b:low"
            "openai-codex/gpt-6-luna:low"
            "google-ai-ultra/gemini-3.5-flash-lite:minimal"
          ];
          advisor = [
            "google-ai-ultra/gemini-4-neon:medium"
            "openai-codex/gpt-6.3-astra:medium"
            "openrouter/deepseek/deepseek-v4.1-flash-1214:high"
          ];
          vision = [
            "openai-codex/gpt-6.2-sol:medium"
            "google-ai-ultra/gemini-4-carbon:medium"
            "openrouter/deepseek/deepseek-v4.1-flash-1214:low"
          ];
          commit = [
            "openrouter/qwen/qwen4-35b-a3b:low"
            "openai-codex/gpt-6-luna:low"
          ];
          tiny = [
            "openrouter/qwen/qwen4-35b-a3b:low"
            "google-ai-ultra/gemini-3.5-flash-lite:minimal"
          ];
          widget = [
            "openrouter/qwen/qwen4-35b-a3b:low"
            "openai-codex/gpt-6-luna:low"
          ];
          judge = [
            "openrouter/liquid/d1.3-ultra"
            "openrouter/perplexity/pplx-decider-v1.3:free"
            "openrouter/typesafe/jev-1.13"
          ];
          web = [
            "web/exa"
            "google-ai-ultra/gemini-3.5-flash-lite"
            "openai-codex/gpt-6-luna"
          ];
          dictation = [
            "local/parakeet-tdt-0.6b-v2"
          ];
          speech = [ ];
        };
      };
      providers.openaiLiveSteering = true;
      edit = {
        mode = "magic";
        magic.model = "@smol";
        autoRepair.enabled = true;
      };
      find.verifyModel = "openrouter/liquid/d1.3-ultra";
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
          sonic = "@smol";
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
          "deepseek-v4.1-flash-1214" = "high";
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
  deepSeekProviders = [
    "cloudflare"
    "crusoe"
    "modal"
    "inference-net"
  ];
  ompModels = {
    providers.openrouter.modelOverrides."deepseek/deepseek-v4.1-flash-1214".compat.openRouterRouting = {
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
        (merge ".omp/agent/config.yml" ompConfig)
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
