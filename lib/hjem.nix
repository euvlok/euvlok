{ inputs }:
/**
  Evaluate Hjem user modules and build a standalone profile without activating
  an operating system configuration

  # Inputs

  `system`: Nix platform. `user`: login name. `directory`: absolute user home.
  `modules`: Hjem user modules. `pkgs`: optional replacement for the shared
  package set with euvlok's overlays and unfree packages enabled

  # Type

  `hjemConfiguration :: { system, user, directory, modules, pkgs? } -> AttrSet`

  # Examples

  `hjemConfiguration { system = "x86_64-linux"; user = "ada"; directory =
  "/home/ada"; modules = []; }` => standalone manifest, packages and activator
*/
{
  system,
  user,
  directory,
  modules,
  pkgs ? import inputs.nixpkgs {
    inherit system;
    config.allowUnfree = true;
    overlays = [ inputs.self.overlays.default ];
  },
}:
let
  inherit (pkgs) lib;
  darwin = pkgs.stdenv.hostPlatform.isDarwin;
  platform = if darwin then inputs.nix-darwin.lib.darwinSystem else inputs.nixpkgs.lib.nixosSystem;
  os = platform {
    modules = [
      inputs.hjem.${if darwin then "darwinModules" else "nixosModules"}.default
      {
        nixpkgs.pkgs = pkgs;
        users.users.${user}.home = directory;
        hjem.users.${user}.imports = [ inputs.self.hjemModules.core ] ++ modules;
      }
      (
        if darwin then
          {
            system.primaryUser = user;
            system.stateVersion = 7;
          }
        else
          {
            users.users.${user}.isNormalUser = true;
            system.stateVersion = "26.11";
          }
      )
    ];
  };
  profile = os.config.hjem.users.${user};
  failures = lib.lists.filter (entry: !entry.assertion) profile.assertions;
  files = lib.lists.concatMap lib.attrsets.attrValues [
    profile.files
    profile.xdg.cache.files
    profile.xdg.config.files
    profile.xdg.data.files
    profile.xdg.state.files
  ];
  inherit (inputs.hjem.hjem-lib.${system}) fileToJson;
  standalone = {
    manifest = {
      version = 3;
      files = map fileToJson (lib.lists.filter (f: f.enable) files);
    };
    inherit (profile) packages;
  };
  source = pkgs.writeText "${user}-hjem.nix" ''
    builtins.fromJSON ${lib.strings.escapeNixString (lib.strings.toJSON standalone)}
  '';
in
assert lib.asserts.assertMsg (failures == [ ]) (
  lib.strings.concatMapStringsSep "\n" (a: a.message) failures
);
standalone
// {
  activate = pkgs.writeShellScriptBin "activate" ''
    set -e
    if [[ $(id -un) != ${lib.strings.escapeShellArg user} || $HOME != ${lib.strings.escapeShellArg directory} ]]; then
      echo 'Refusing to activate a profile for a different account or home directory' >&2
      exit 1
    fi
    ${lib.meta.getExe os.config.hjem.cli.package} standalone switch --config ${source}
    cd "$HOME"
    source ${profile.environment.loadEnv}
    export PATH=${lib.strings.escapeShellArg "${profile.xdg.state.directory}/hjem/standalone/current-profile/bin"}:"$PATH"
    ${profile.euvlok.home.activation}
  '';
}
