{
  config,
  lib,
  pkgs,
  ...
}:
let
  inherit (pkgs.stdenvNoCC.hostPlatform) isDarwin isLinux;
  fontDir =
    if isDarwin then "${config.directory}/Library/Fonts" else "${config.xdg.data.directory}/fonts";

  managedTokenFile = config.euvlok.home.fonts.tokenFile;
  tokenFile =
    if managedTokenFile != null then
      managedTokenFile
    else
      config.sops.secrets."forgejo/fonts_token".path;
  credentialHelper = pkgs.writeShellApplication {
    name = "git-credential-fonts";
    text = ''
      if [[ $1 == get ]]; then
        printf 'password=%s\n' "$(<${lib.strings.escapeShellArg tokenFile})"
      fi
    '';
  };

  sources = {
    akzidenz-grotesk-pro = {
      directory = "AkzidenzGroteskPro";
      rev = "291319ea20f32111a41d5e4259d664de9db2dd6a";
      count = 30;
    };
    suisse-intl = {
      directory = "SuisseIntl";
      rev = "5f1d2f4e70c66a61f66e8b9e6045969060dcb730";
      count = 18;
    };
    satoshi = {
      directory = "Satoshi";
      rev = "e342943ea7ac02a68cc8ae453f2ab8cd41330fff";
      outputs = [
        "otf"
        "variable"
      ];
      count = 12;
    };
    tiempos = {
      directory = "Tiempos";
      rev = "34ff55bbe75de905da50ac458f4e5d2e6414478b";
      count = 32;
    };
    minion-math = {
      directory = "MinionMath";
      rev = "40b788dbdd17fd6917a3fbbf4199229746d91e68";
      archive = "Minion Math 1.026.zip";
      count = 20;
    };
  }
  // lib.attrsets.optionalAttrs config.rum.programs.ghostty.enable {
    berkeley-mono = {
      directory = "BerkeleyMono";
      rev = "fb974d522b9cd9a19b53971f58790b34d59b08e3";
      outputs = [
        "variable"
        "berkeley-maple-nf"
      ];
      count = 17;
    };
  }
  // lib.attrsets.optionalAttrs isLinux {
    macos-helvetica = {
      directory = "Helvetica";
      rev = "4e3dec3384140b939673e9675e608b739507cfde";
      count = 2;
    };
    macos-sf-pro = {
      directory = "SFPro";
      rev = "42384ff6a59315d17c6334ef6eebd453d5f6b3dd";
      count = 2;
    };
  };

  # Restrict the helper to this installer and keep tokens out of the Nix store.
  installers = lib.attrsets.mapAttrsToList (
    repo:
    {
      directory,
      rev,
      count,
      outputs ? [ ],
      archive ? null,
    }:
    let
      url = "https://git.tenjin-dk.com/ashuramaru/${repo}.git";
      ref = "git+${url}?rev=${rev}";
      targets = if outputs == [ ] then [ ref ] else map (attr: "${ref}#${attr}") outputs;
      gitConfig = (pkgs.formats.gitIni { }).generate "git-${repo}.conf" {
        credential = {
          helper = "";
          interactive = false;
          useHttpPath = true;
          ${url} = {
            username = "ashuramaru";
            helper = lib.meta.getExe credentialHelper;
          };
        };
      };
    in
    pkgs.writeShellApplication {
      name = "install-${repo}";
      runtimeInputs = [
        pkgs.coreutils
        pkgs.git
        pkgs.nix
        (if archive == null then pkgs.findutils else pkgs.unzip)
      ]
      ++ lib.lists.optional isLinux pkgs.fontconfig;
      runtimeEnv = {
        dest = "${fontDir}/${directory}";
        stamp =
          rev + lib.strings.optionalString (outputs != [ ]) ":${lib.strings.concatStringsSep "," outputs}";
        GIT_CONFIG_GLOBAL = gitConfig;
        GIT_TERMINAL_PROMPT = "0";
      };
      text = ''
        if [[ -L "$dest" || ( -e "$dest" && ! -f "$dest/.stamp" ) ]]; then
          echo "${repo}: leaving unmanaged $dest untouched" >&2
          exit 0
        fi
        if [[ -f "$dest/.stamp" && $(cat "$dest/.stamp") == "$stamp" ]]; then
          exit 0
        fi

        if [[ ! -s ${lib.strings.escapeShellArg tokenFile} ]]; then
          echo "${repo}: skipping private font sync (no Forgejo token)" >&2
          exit 0
        fi

        parent=''${dest%/*}
        mkdir -p "$parent"
        tmp=$(mktemp -d "$parent/.${repo}.XXXXXXXX")
        trap 'rm -rf "$tmp"' EXIT
        if ! nix ${
          if archive == null then "build" else "flake prefetch"
        } --out-link "$tmp/source" ${lib.strings.escapeShellArgs targets}; then
          echo "${repo}: skipping private font sync" >&2
          exit 0
        fi

        mkdir "$tmp/fonts"
        ${
          if archive == null then
            # Tiempos combines the three families with symlinkJoin.
            ''
              find -L "$tmp"/source*/share/fonts -type f \( -iname '*.ttf' -o -iname '*.otf' -o -iname '*.ttc' \) \
                -exec install -m444 -t "$tmp/fonts" {} +
            ''
          else
            ''
              unzip -qj "$tmp/source"/${lib.strings.escapeShellArg archive} '*.otf' -d "$tmp/fonts"
              chmod 444 "$tmp/fonts/"*.otf
            ''
        }
        shopt -s nullglob
        files=("$tmp/fonts/"*)
        if (( ''${#files[@]} != ${toString count} )); then
          echo "${repo}: expected ${toString count} font files, got ''${#files[@]}" >&2
          exit 1
        fi
        printf '%s\n' "$stamp" > "$tmp/fonts/.stamp"
        if [[ -d "$dest" ]]; then
          mv "$dest" "$tmp/previous"
        fi
        mv "$tmp/fonts" "$dest"
        ${lib.strings.optionalString isLinux ''
          fc-cache -f "$dest"
        ''}
      '';
    }
  ) sources;
in
{
  options.euvlok.home.fonts.tokenFile = lib.options.mkOption {
    type = lib.types.nullOr lib.types.str;
    default = null;
    description = ''
      Optional externally managed path to the Forgejo token used for private
      font sync. When unset, user-level sops-nix decrypts `forgejo/fonts_token`.
    '';
  };

  config = {
    sops.secrets = lib.attrsets.optionalAttrs (managedTokenFile == null) {
      "forgejo/fonts_token" = {
        sopsFile = ../../../secrets/ashuramaruzxc/shared.yaml;
      };
    };

    packages = installers;
    euvlok.home.activation = lib.strings.concatMapStringsSep "\n" lib.meta.getExe installers;
  };
}
