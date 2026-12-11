{ codexDesktop }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  desktop = codexDesktop.override {
    enableComputerUseUi = true;
    linuxFeatureIds = [
      "appshots"
      "codex-micro"
      "pet-overlay"
      "read-aloud"
      "remote-mobile-control"
      "tray-usage"
      "ui-tweaks"
    ];
  };
  cli = lib.meta.getExe' config.euvlok.home.codex.package "codex";
in
{
  packages = [
    (pkgs.symlinkJoin {
      name = "${desktop.name}-codex-cli-path";
      paths = [ desktop ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        rm "$out/bin/codex-desktop"
        makeWrapper ${desktop}/bin/codex-desktop "$out/bin/codex-desktop" \
          --set-default CODEX_CLI_PATH ${cli}
        entry=share/applications/codex-desktop.desktop
        rm "$out/$entry"
        substitute "${desktop}/$entry" "$out/$entry" \
          --replace-fail '${desktop}/bin/codex-desktop' "$out/bin/codex-desktop"
      '';
      inherit (desktop) meta;
    })
  ];
}
