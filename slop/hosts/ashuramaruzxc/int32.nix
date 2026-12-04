/**
  Instantiate this host's Codex, Claude Code, and Antigravity CLI Home Manager module

  # Inputs

  `args` (attribute set)
  : `codexDesktopModule` (required)
    : Home Manager module defining `programs.codexDesktopLinux`

  # Type
  ```
  unsignedInt32 :: { codexDesktopModule :: Module; } -> Module
  ```

  # Examples
  :::{.example}
  ## `unsignedInt32` usage example
  ```nix
  (unsignedInt32 { inherit codexDesktopModule; } { inherit config; })
    .programs.codexDesktopLinux.enable
  => true
  ```
  :::
*/
{ codexDesktopModule }: { config, ... }: {
  imports = [
    codexDesktopModule
    ../clients.nix
    ./secrets.nix
    ./workspace.nix
  ];
  programs.codexDesktopLinux = {
    enable = true;
    computerUseUi.enable = true;
    remoteMobileControl.enable = true;
    linuxFeatures = [
      "appshots"
      "codex-micro"
      "pet-overlay"
      "tray-usage"
      "ui-tweaks"
      "read-aloud"
    ];
    cliPackage = config.euvlok.home.codex.package;
  };
}
