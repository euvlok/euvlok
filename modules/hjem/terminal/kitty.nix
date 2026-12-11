{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin;
in
{
  rum.programs.kitty.settings = {
    kitty_mod = if isDarwin then "cmd" else "ctrl";
    scrollback_lines = 10000000;
    repaint_delay = 10;
    tab_bar_style = "powerline";
    notify_on_cmd_finish = "unfocused 5.0";
    shell_integration = "no-rc";
    map = [
      "kitty_mod+shift+c copy_to_clipboard"
      "kitty_mod+shift+v paste_from_clipboard"
      "kitty_mod+t new_window"
      "kitty_mod+shift+backspace close_window"
    ];
  }
  // lib.attrsets.optionalAttrs isDarwin {
    macos_option_as_alt = "yes";
    macos_quit_when_last_window_closed = "yes";
  };
  xdg.config.files."kitty/macos-launch-services-cmdline" =
    lib.modules.mkIf (config.rum.programs.kitty.enable && isDarwin)
      {
        text = "--single-instance";
      };
}
