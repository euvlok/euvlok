{
  config,
  lib,
  pkgs,
  ...
}@args:
{
  options.euvlok.home.hyprland.enable = lib.options.mkEnableOption "Hyprland";

  config = lib.modules.mkIf config.euvlok.home.hyprland.enable (
    {
      packages = [
        pkgs.hyprland
        pkgs.xwayland
      ];
      euvlok.home.activation =
        (import ../on-change.nix args) "hyprland"
          [
            config.xdg.config.files."hypr/hyprland.lua".source
          ]
          ''
            if [ -d "''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/hypr" ] || [ -d /tmp/hypr ]; then
              for instance in $(${pkgs.hyprland}/bin/hyprctl instances -j | ${pkgs.jq}/bin/jq -r '.[].instance'); do
                ${pkgs.hyprland}/bin/hyprctl -i "$instance" reload config-only
              done
            fi
          '';
      xdg.config.files."hypr/.luarc.json".text = builtins.toJSON {
        workspace.library = [ "${pkgs.hyprland}/share/hypr/stubs" ];
        diagnostics.globals = [ "hl" ];
      };
      xdg.config.files."hypr/hyprland.lua".text = lib.modules.mkBefore ''
        hl.on("hyprland.start", function()
          hl.exec_cmd("${pkgs.dbus}/bin/dbus-update-activation-environment --systemd DISPLAY HYPRLAND_INSTANCE_SIGNATURE WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_TYPE && systemctl --user stop hyprland-session.target && systemctl --user start hyprland-session.target")
        end)

        hl.config({
          ecosystem = { no_update_news = true },
          cursor = { no_hardware_cursors = 1 },
        })

        -- Audio control
        hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%+"))
        hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
        hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))
        hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"))
        hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"))
        hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"))
        hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"))

        for workspace = 1, 10 do
          local key = workspace % 10
          hl.bind("SUPER + " .. key, hl.dsp.focus({ workspace = workspace }))
          hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
        end

        hl.window_rule({
          name = "shared-suppress-maximize",
          match = { class = ".*" },
          suppress_event = "maximize",
        })
      '';
    }
    // lib.attrsets.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
      systemd.targets = {
        tray = {
          description = "System tray";
          requires = [ "graphical-session-pre.target" ];
        };
        hyprland-session = {
          description = "Hyprland compositor session";
          documentation = [ "man:systemd.special(7)" ];
          bindsTo = [ "graphical-session.target" ];
          wants = [ "graphical-session-pre.target" ];
          after = [ "graphical-session-pre.target" ];
          unitConfig.PropagatesStopTo = "graphical-session.target";
        };
      };
    }
  );
}
