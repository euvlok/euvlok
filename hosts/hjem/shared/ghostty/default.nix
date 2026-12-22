{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  cfg = config.euvlok.home.ghostty.snow;

  /**
    Build a Ghostty GLSL shader with platform orientation and color macros.

    # Inputs

    `name`
    : Derivation file name for the generated shader

    `path`
    : Path to the GLSL shader template

    # Type
    ```
    mkSnowShader :: String -> Path -> Derivation
    ```

    # Examples
    :::{.example}
    ## `mkSnowShader` usage example
    ```nix
    mkSnowShader "ghostty-snow.glsl" ./snow.glsl
    => <derivation ghostty-snow.glsl>
    ```
    :::
  */
  mkSnowShader =
    name: path:
    pkgs.writeText name ''
      #define Y_IS_DOWN ${if isDarwin then "1" else "0"}
      #define LINEAR_COLOR ${if isDarwin then "0" else "1"}
      ${lib.strings.fileContents path}
    '';

  animatedShaderPath = "${config.xdg.config.directory}/ghostty/shaders/snow.glsl";
  staticShaderPath = "${config.xdg.config.directory}/ghostty/shaders/snow-static.glsl";
  stateDir = "${config.xdg.state.directory}/ghostty";
  powerConfPath = "${stateDir}/power.conf";

  powerWatch = pkgs.stdenv.mkDerivation (finalAttrs: {
    pname = "ghostty-shader-power-watch";
    version = "1.0.0";
    src = ./power-watch.c;
    dontUnpack = true;
    buildPhase = ''
      runHook preBuild
      "$CC" -O2 -Wall -Wextra -Werror "$src" \
        -framework IOKit -framework CoreFoundation \
        -o "${finalAttrs.pname}"
      runHook postBuild
    '';
    installPhase = ''
      runHook preInstall
      install -Dm755 "${finalAttrs.pname}" "$out/bin/${finalAttrs.pname}"
      runHook postInstall
    '';
    meta.mainProgram = finalAttrs.pname;
  });

  powerWatchExe = lib.meta.getExe powerWatch;

  shaderToggle = pkgs.writeShellApplication {
    name = "ghostty-shader-toggle";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.diffutils
      pkgs.gnugrep
    ]
    ++ lib.lists.optionals (!isDarwin) [ pkgs.procps ];
    text = ''
      state_dir=${lib.strings.escapeShellArg stateDir}
      power_conf=${lib.strings.escapeShellArg powerConfPath}
      pin_file="$state_dir/manual-mode"
      animated_shader=${lib.strings.escapeShellArg animatedShaderPath}
      static_shader=${lib.strings.escapeShellArg staticShaderPath}

      query_power() {
        ${if isDarwin then ''"${powerWatchExe}" --query'' else ''printf 'ac\n' ''}
      }

      reload_ghostty() {
        ${
          if isDarwin then
            # BSD pkill excludes ancestors by default; -a matches parent Ghostty.
            "/usr/bin/pkill -a -USR2 -x ghostty 2>/dev/null || true"
          else
            "pkill -USR2 -x ghostty 2>/dev/null || true"
        }
      }

      current_mode() {
        if [ ! -f "$power_conf" ]; then
          printf 'animated\n'
          return
        fi
        if grep -Fq "$static_shader" "$power_conf"; then
          printf 'static\n'
        elif grep -Fq "custom-shader-animation = true" "$power_conf"; then
          printf 'animated\n'
        else
          printf 'off\n'
        fi
      }

      write_mode() {
        local mode="$1"
        local tmp
        mkdir -p -- "$state_dir"
        tmp=$(mktemp "$state_dir/.power.conf.XXXXXX")
        case "$mode" in
          animated)
            {
              printf 'custom-shader =\n'
              printf 'custom-shader = %s\n' "$animated_shader"
              printf 'custom-shader-animation = true\n'
            } >"$tmp"
            ;;
          static)
            {
              printf 'custom-shader =\n'
              printf 'custom-shader = %s\n' "$static_shader"
              printf 'custom-shader-animation = false\n'
            } >"$tmp"
            ;;
          off)
            {
              printf 'custom-shader =\n'
              printf 'custom-shader-animation = false\n'
            } >"$tmp"
            ;;
          *)
            rm -f -- "$tmp"
            printf 'unknown mode: %s\n' "$mode" >&2
            return 2
            ;;
        esac

        if [ -f "$power_conf" ] && cmp -s "$tmp" "$power_conf"; then
          rm -f -- "$tmp"
          return 0
        fi
        mv -f -- "$tmp" "$power_conf"
        reload_ghostty
      }

      sync_power() {
        if [ -f "$pin_file" ]; then
          return 0
        fi
        local source="''${1:-$(query_power)}"
        if [ "$source" = "battery" ]; then
          write_mode static
        else
          write_mode animated
        fi
      }

      action="''${1:-cycle}"
      case "$action" in
        animated | static | off)
          mkdir -p -- "$state_dir"
          printf '%s\n' "$action" >"$pin_file"
          write_mode "$action"
          printf 'ghostty shader: %s (pinned)\n' "$action"
          ;;
        auto)
          rm -f -- "$pin_file"
          source=$(query_power)
          sync_power "$source"
          printf 'ghostty shader: %s (auto, %s)\n' "$(current_mode)" "$source"
          ;;
        sync)
          sync_power "''${2:-}"
          ;;
        status)
          mode=$(current_mode)
          source=$(query_power)
          if [ -f "$pin_file" ]; then
            printf 'ghostty shader: %s (pinned, power=%s)\n' "$mode" "$source"
          else
            printf 'ghostty shader: %s (auto, power=%s)\n' "$mode" "$source"
          fi
          ;;
        cycle)
          if [ -f "$pin_file" ] && [ "$(cat "$pin_file")" = "off" ]; then
            rm -f -- "$pin_file"
            source=$(query_power)
            sync_power "$source"
            printf 'ghostty shader: %s (auto, %s)\n' "$(current_mode)" "$source"
          else
            mode=$(current_mode)
            case "$mode" in
              animated) next="static" ;;
              static) next="off" ;;
              *) next="animated" ;;
            esac
            mkdir -p -- "$state_dir"
            printf '%s\n' "$next" >"$pin_file"
            write_mode "$next"
            printf 'ghostty shader: %s (pinned)\n' "$next"
          fi
          ;;
        *)
          printf 'usage: ghostty-shader-toggle [animated|static|off|auto|status|sync]\n' >&2
          exit 2
          ;;
      esac
    '';
  };

  label = "org.euvlok.ghostty-shader-power";
  plist = "Library/LaunchAgents/${label}.plist";
  launchAgent = config.files.${plist}.source;
in
{
  options.euvlok.home.ghostty.snow = {
    enable = lib.options.mkEnableOption "Ghostty snow shader" // {
      default = true;
    };
    animation = lib.options.mkOption {
      type = lib.types.enum [
        true
        false
        "always"
      ];
      default = true;
      description = "Default Ghostty custom-shader-animation mode.";
    };
    powerAware.enable =
      lib.options.mkEnableOption "AC/battery Ghostty shader switching and toggle CLI"
      // {
        default = isDarwin;
      };
  };

  config = lib.modules.mkIf (config.rum.programs.ghostty.enable && cfg.enable) (
    lib.modules.mkMerge [
      {
        xdg.config.files = {
          "ghostty/shaders/snow.glsl".source = mkSnowShader "ghostty-snow.glsl" ./snow.glsl;
          "ghostty/shaders/snow-static.glsl".source =
            mkSnowShader "ghostty-snow-static.glsl" ./snow-static.glsl;
        };

        rum.programs.ghostty.settings = {
          custom-shader = [ animatedShaderPath ];
          custom-shader-animation = lib.modules.mkDefault cfg.animation;
          config-file = lib.lists.optionals cfg.powerAware.enable [ "?${powerConfPath}" ];
        };
      }
      (lib.modules.mkIf cfg.powerAware.enable {
        packages = [ shaderToggle ] ++ lib.lists.optionals isDarwin [ powerWatch ];
      })
      (lib.modules.mkIf (cfg.powerAware.enable && isDarwin) {
        files.${plist} = {
          type = "copy";
          permissions = "0644";
          generator =
            value: pkgs.writeText "${label}.plist" (lib.generators.toPlist { escape = true; } value);
          value = {
            Label = label;
            ProgramArguments = [
              powerWatchExe
              (lib.meta.getExe shaderToggle)
            ];
            RunAtLoad = true;
            KeepAlive = {
              Crashed = true;
              SuccessfulExit = false;
            };
            ProcessType = "Background";
          };
        };

        euvlok.home.activation = ''
          (
            domain="gui/$(/usr/bin/id -u)"
            /bin/launchctl print "$domain" >/dev/null 2>&1 || exit 0
            state=${lib.strings.escapeShellArg "${stateDir}/power-watch-launchd"}
            if /bin/launchctl print "$domain/${label}" >/dev/null 2>&1; then
              [ "$(/usr/bin/readlink "$state" 2>/dev/null)" != '${launchAgent}' ] || exit 0
              /bin/launchctl bootout "$domain/${label}"
            fi
            /bin/launchctl bootstrap "$domain" "$HOME/${plist}"
            mkdir -p -- "$(dirname "$state")"
            ln -sfn '${launchAgent}' "$state"
          )
        '';
      })
    ]
  );
}
