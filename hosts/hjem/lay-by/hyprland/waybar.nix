{
  config,
  euvlokData,
  lib,
  osConfig,
  pkgs,
  stylixInput,
  ...
}@args:
let
  bar = lib.trivial.importJSON (euvlokData + "/waybar/lay-by.json");
  nvidiaStatus = pkgs.writeShellApplication {
    name = "waybar-nvidia-status";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      runtime_dir="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
      if [ -e "$runtime_dir/gamemode-active" ]; then
        printf 'GM\n'
        exit 0
      fi

      if ! command -v nvidia-smi >/dev/null 2>&1; then
        exit 0
      fi

      if ! stats="$(nvidia-smi --query-gpu=temperature.gpu,utilization.gpu --format=csv,noheader,nounits 2>/dev/null)"; then
        exit 0
      fi

      IFS=',' read -r temp gpu <<<"$stats"
      temp="''${temp//[[:space:]]/}"
      gpu="''${gpu//[[:space:]]/}"
      threshold=76

      if ((temp > threshold)); then
        printf '%s %%{F#FE3120}%s°C\n' "$gpu" "$temp"
      else
        printf '%s%% %s°C\n' "$gpu" "$temp"
      fi
    '';
  };
in
{
  packages = [ pkgs.waybar ];
  xdg.config.files."waybar/config".text = builtins.toJSON [
    (lib.attrsets.recursiveUpdate bar {
      "custom/music".exec = lib.trivial.readFile ./scripts/music.sh;
      "custom/nvidia".exec = lib.meta.getExe nvidiaStatus;
      "custom/weather".exec = lib.trivial.readFile ./scripts/weather.sh;
    })
  ];
  xdg.config.files."waybar/style.css".text =
    let
      inherit (osConfig.stylix) fonts opacity;
      colors = osConfig.lib.stylix.colors.withHashtag;
      palette = map (i: "base0${lib.toHexString i}") (lib.range 0 15);
      workspace = place: ''
        .modules-${place} #workspaces button { border-bottom: 3px solid transparent; }
        .modules-${place} #workspaces button.focused,
        .modules-${place} #workspaces button.active { border-bottom: 3px solid @base05; }
        .modules-${place} #workspaces button.urgent {
          border-bottom: 3px solid @base08; background-color: @base08; color: @base00;
        }
      '';
    in
    lib.concatMapStringsSep "\n" (c: "@define-color ${c} ${colors.${c}};") palette
    + ''
      window#waybar, tooltip { background: alpha(@base00, ${toString opacity.desktop}); color: @base05; }
      tooltip { border-color: @base0D; }
      tooltip label { color: @base05; }
      * { font-family: "${fonts.monospace.name}"; font-size: ${toString fonts.sizes.desktop}pt; }
    ''
    + builtins.readFile (stylixInput + /modules/waybar/base.css)
    + lib.concatMapStrings workspace [
      "left"
      "center"
      "right"
    ]
    + builtins.readFile ./waybar.css;
  euvlok.home.activation =
    (import ../../../../modules/hjem/wm/on-change.nix args) "waybar"
      [
        config.xdg.config.files."waybar/config".source
        config.xdg.config.files."waybar/style.css".source
      ]
      ''
        ${pkgs.procps}/bin/pkill -u "$(id -u)" -USR2 -x waybar || [ $? -eq 1 ]
      '';
}
