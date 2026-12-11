{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.zed-editor;
  json = pkgs.formats.json { };
  mcp = config.programs.mcp or { };
  servers = lib.optionalAttrs (cfg.enableMcpIntegration && (mcp.enable or false)) (
    lib.mapAttrs (
      _: server:
      lib.optionalAttrs ((server.command or null) != null) { args = [ ]; }
      // lib.filterAttrs (_: value: value != null) server
    ) mcp.servers
  );
  settings =
    cfg.userSettings
    // lib.optionalAttrs (cfg.extensions != [ ]) {
      auto_install_extensions =
        lib.genAttrs cfg.extensions (_: true) // (cfg.userSettings.auto_install_extensions or { });
    }
    // lib.optionalAttrs (servers != { }) {
      context_servers = servers // (cfg.userSettings.context_servers or { });
    };
  json5 = pkgs.python3Packages.toPythonApplication pkgs.python3Packages.json5;
  merge =
    name: empty: value: operation:
    let
      static = json.generate "zed-${name}.json" value;
    in
    ''
      (
        set -eu
        dir=${lib.escapeShellArg "${config.xdg.config.directory}/zed"}
        mkdir -p -- "$dir"
        target="$dir/${name}.json"
        tmp=$(mktemp "$dir/.${name}.XXXXXX")
        trap 'rm -f -- "$tmp" "$tmp.input"' EXIT
        if [ -s "$target" ]; then
          ${lib.getExe json5} --as-json "$target" > "$tmp.input"
        else
          printf '%s\n' '${empty}' > "$tmp.input"
        fi
        ${lib.getExe pkgs.jq} --slurpfile managed ${static} ${lib.escapeShellArg operation} "$tmp.input" > "$tmp"
        if [ -L "$target" ] || ! cmp -s "$target" "$tmp"; then mv -f -- "$tmp" "$target"; fi
      )
    '';
in
{
  imports = [ ../core.nix ];
  options.programs.zed-editor = {
    enable = lib.mkEnableOption "Zed" // {
      default = config.euvlok.home.zed-editor.enable;
    };
    package = lib.mkPackageOption pkgs "zed-editor" { };
    extensions = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
    };
    extraPackages = lib.mkOption {
      type = lib.types.listOf lib.types.package;
      default = [ ];
    };
    userSettings = lib.mkOption {
      inherit (json) type;
      default = { };
    };
    userKeymaps = lib.mkOption {
      type = lib.types.listOf json.type;
      default = [ ];
    };
    settingsFilter = lib.mkOption {
      type = lib.types.str;
      default = ".";
      description = "jq filter applied after merging managed settings with Zed's mutable settings";
    };
    enableMcpIntegration = lib.mkEnableOption "Zed MCP integration";
    installRemoteServer = lib.mkEnableOption "the Zed remote server";
  };
  config = lib.mkIf cfg.enable {
    packages = [
      (pkgs.symlinkJoin {
        name = "${cfg.package.name}-wrapped";
        paths = [ cfg.package ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''wrapProgram "$out/bin/${
          cfg.package.meta.mainProgram or "zeditor"
        }" --suffix PATH : ${lib.makeBinPath cfg.extraPackages}'';
      })
    ];
    files = lib.mkIf (cfg.installRemoteServer && cfg.package ? remote_server) {
      ".zed_server/${cfg.package.remoteServerExecutableName}".source =
        lib.getExe' cfg.package.remote_server cfg.package.remoteServerExecutableName;
    };
    euvlok.home.activation = lib.concatLines [
      (merge "settings" "{}" settings (". * $managed[0] | " + cfg.settingsFilter))
      (lib.optionalString (cfg.userKeymaps != [ ]) (
        merge "keymap" "[]" cfg.userKeymaps
          ". + $managed[0] | group_by(.context) | map(reduce .[] as $item ({}; . * $item))"
      ))
      (lib.optionalString pkgs.stdenv.hostPlatform.isDarwin ''
        /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$HOME/Applications/Nix User Apps/Zed.app"
        ${lib.getExe pkgs.duti} -s dev.zed.Zed public.plain-text editor
        ${lib.getExe pkgs.duti} -s dev.zed.Zed public.source-code editor
      '')
    ];
    xdg.mime-apps.default-applications = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
      "text/plain" = lib.mkDefault "dev.zed.Zed.desktop";
      "application/x-zerosize" = lib.mkDefault "dev.zed.Zed.desktop";
    };
  };
}
