{
  config,
  pkgs,
  lib,
  ...
}:
let
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin;

  cfg = config.rum.programs.ghostty;
  superKey = if isDarwin then "super" else "ctrl";
  /**
    Make a Ghostty binding that uses Command on Darwin or Control elsewhere

    # Inputs

    `key`
    : Ghostty key name, optionally prefixed with another modifier

    `command`
    : Ghostty action, including any argument

    # Type
    ```
    mkSuper :: String -> String -> String
    ```

    # Examples
    :::{.example}
    ## `mkSuper` usage example
    ```nix
    mkSuper "shift+v" "paste_from_clipboard"
    => "${superKey}+shift+v=paste_from_clipboard"
    ```
    :::
  */
  mkSuper = key: command: "${superKey}+${key}=${command}";

  # Source: https://vt100.net/docs/vt100-ug/chapter3.html
  # Converter: https://www.rapidtables.com/convert/number/hex-to-octal.html
  ctrl =
    let
      x = "\\x";
    in
    {
      # SOH (Function Mnemonic) = 001 (Octal Code Transmitted) -> "\x01" (string literal)
      SOH = "${x}01"; # Start of heading
      ENQ = "${x}05"; # Enquiry
      ESC = "${x}1b"; # Escape

      # "2 ↓" Key on Physical Keypad Keyboard
      WORD_BACK = "${x}62"; # b
      # "6 →" Key on Physical Keypad Keyboard
      WORD_FORWARD = "${x}66"; # f
    };

  mkKeybindings = {
    cursor = [
      (mkSuper "left" "text:${ctrl.SOH}")
      (mkSuper "right" "text:${ctrl.ENQ}")

      "alt+left=text:${ctrl.ESC}${ctrl.WORD_BACK}"
      "alt+right=text:${ctrl.ESC}${ctrl.WORD_FORWARD}"
    ];

    screen = [ (mkSuper "g" "write_screen_file:open") ];

    font = [
      (mkSuper "0" "reset_font_size")

      (mkSuper "equal" "increase_font_size:1")
      "${superKey}+shift+equal=increase_font_size:1"

      (mkSuper "minus" "decrease_font_size:1")
      "${superKey}+shift+minus=decrease_font_size:1"
    ];

    clipboard = [ (mkSuper "shift+v" "paste_from_clipboard") ];

    misc = [
      (mkSuper "a" "select_all")
      (mkSuper "," "reload_config")
    ];
  };
in
{
  rum.programs.ghostty.package = lib.modules.mkIf isDarwin (
    lib.modules.mkDefault pkgs.unstable.ghostty-bin
  );
  xdg.config.files."systemd/user/app-com.mitchellh.ghostty.service" =
    lib.modules.mkIf (cfg.enable && cfg.package != null && !isDarwin)
      {
        source = "${cfg.package}/share/systemd/user/app-com.mitchellh.ghostty.service";
      };
  rum.programs.ghostty.settings = {
    macos-option-as-alt = lib.modules.mkIf isDarwin true;
    adjust-underline-position = 4;
    clipboard-paste-protection = false;
    confirm-close-surface = false;
    cursor-style-blink = false;
    keybind = lib.lists.concatLists (lib.attrsets.attrValues mkKeybindings);
    quit-after-last-window-closed = true;
    scrollback-limit = 10 * 10000000;
  };
}
