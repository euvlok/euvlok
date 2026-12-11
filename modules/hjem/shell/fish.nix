{
  config,
  lib,
  pkgs,
  ...
}:
let
  replay = pkgs.fetchFromGitHub {
    owner = "jorgebucaran";
    repo = "replay.fish";
    rev = "d2ecacd3fe7126e822ce8918389f3ad93b14c86c";
    hash = "sha256-TzQ97h9tBRUg+A7DSKeTBWLQuThicbu19DHMwkmUXdg=";
  };
  functions = {
    nix-build-file = {
      description = "Build a Nix file using callPackage";
      body = ''
        set file "$argv[1]"
        set args "{}"

        if test -n "$argv[2]"
            set args "$argv[2]"
        end

        set expanded_file (realpath -- "$file"); or return
        nix-build --argstr file "$expanded_file" -E "{ file }: (import <nixpkgs> {}).callPackage (/. + file) $args"
      '';
    };

    clean-roots = {
      description = "Clean up nix store roots";
      body = ''
        nix-store --gc --print-roots \
        | rg --no-filename -v '^(/nix/var|/run/\w+-system|\{|/proc)' \
        | rg --no-filename -v 'home-manager|hjem|flake-registry\.json' \
        | rg --no-filename -o -r '$1' '^(\S+)' \
        | xargs -L1 unlink
      '';
    };

    xdg-data-dirs = {
      description = "List XDG data directories with indices";
      body = ''
        echo "$XDG_DATA_DIRS" | tr ':' '\n' | nl -v 0
      '';
    };

    rebuild = {
      description = "Rebuild system configuration (NixOS or Darwin)";
      body = ''
        set uname_str (uname -s)
        if string match -q -i "*linux*" -- "$uname_str"
            nixos-rebuild switch --use-remote-sudo --flake /etc/nixos/ $argv
        else
            darwin-rebuild switch --flake /etc/nixos/ $argv
        end
      '';
    };

    update = {
      description = "Update shared flake inputs";
      body = ''
        nix flake update --flake (path resolve /etc/nixos) $argv
      '';
    };

    update-users = {
      description = "Update contributor flake inputs";
      body = ''
        set flake_path (path resolve /etc/nixos)
        nix flake update --flake "$flake_path/flake/modules/users" $argv
      '';
    };
  };
in
{
  config = lib.mkIf config.rum.programs.fish.enable {
    # Install vendored plugins directly: classifying their outputs would require
    # building them during evaluation, including on cross-platform consumers
    packages = [
      pkgs.fishPlugins.fzf-fish
      pkgs.fishPlugins.sponge
    ];
    # Rum would assign the literal POSIX expansions before replay can evaluate them
    xdg.config.files."fish/conf.d/rum-environment-variables.fish".text =
      lib.mkForce "replay source ${config.euvlok.home.shell.session}";
    xdg.config.files."fish/functions/replay.fish".source = "${replay}/functions/replay.fish";
    rum.programs.fish = {
      aliases = config.euvlok.home.shell.aliases;
      functions = lib.mapAttrs (
        name: fn:
        pkgs.writers.writeFish "${name}.fish" ''
          function ${name} --description ${lib.escapeShellArg fn.description}
            ${fn.body}
          end
        ''
      ) functions;
      config = lib.mkMerge [
        (lib.mkOrder 100 ''
          if not status is-interactive
            return
          end
        '')
        (lib.mkOrder 1700 (
          import ./integrations.nix {
            inherit config lib pkgs;
            shell = "fish";
          }
        ))
      ];
    };
  };
}
