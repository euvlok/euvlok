{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.rum.programs.yazi;
  plugins = {
    inherit (pkgs.unstable.yaziPlugins)
      diff
      full-border
      smart-enter
      smart-paste
      ;
    system-clipboard = ./system-clipboard.yazi;
  }
  // lib.attrsets.optionalAttrs (config.rum.programs.git.enable or false) {
    inherit (pkgs.unstable.yaziPlugins) git;
  }
  // lib.attrsets.optionalAttrs (config.rum.programs.starship.enable or false) {
    inherit (pkgs.unstable.yaziPlugins) starship;
  };
in
{
  imports = [
    ./keybindings.nix
    ./settings.nix
  ];
  config = lib.modules.mkIf cfg.enable {
    rum.programs.yazi.package = lib.modules.mkDefault pkgs.unstable.yazi;
    packages = [
      pkgs.mediainfo
      pkgs.exiftool
    ]
    ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
      pkgs.wl-clipboard
      pkgs.xclip
    ];
    xdg.config.files =
      lib.mapAttrs' (
        name: source: lib.nameValuePair "yazi/plugins/${name}.yazi" { inherit source; }
      ) plugins
      // {
        "yazi/init.lua".text = ''
          local function setup_plugin(name, opts)
            local ok, plugin = pcall(require, name)
            if ok and type(plugin.setup) == "function" then
              if opts == nil then
                plugin:setup()
              else
                plugin:setup(opts)
              end
            end
          end

          setup_plugin("full-border")
          ${lib.strings.optionalString (config.rum.programs.git.enable or false
          ) ''setup_plugin("git", { order = 1500 })''}
          ${lib.strings.optionalString (config.rum.programs.starship.enable or false
          ) ''setup_plugin("starship")''}
        '';
      };
  };
}
