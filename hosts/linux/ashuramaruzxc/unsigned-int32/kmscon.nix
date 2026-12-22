{
  config,
  lib,
  pkgs,
  ...
}:
let
  berkeleyMonoRev = "fb974d522b9cd9a19b53971f58790b34d59b08e3";
  forgejoCurlConfig = "/run/forgejo-fonts.curl";

  /**
    Fetch a static Berkeley Mono TTF file from the private Forgejo repository at
    build time using a fixed-output derivation.

    # Inputs

    `attrs`
    : Attribute set containing `file` (filename under `fonts/static/normal/`)
      and `hash` (SRI SHA-256 hash of the TTF file).

    # Type
    ```
    fetchBerkeleyMonoTtf :: { file :: String, hash :: String } -> Derivation
    ```

    # Examples
    :::{.example}
    ## `fetchBerkeleyMonoTtf` usage example
    ```nix
    fetchBerkeleyMonoTtf {
      file = "BerkeleyMono-Regular.ttf";
      hash = "sha256-WfecDDo0xj2v7N3XLnQAFoYOWvrNXrOajZTxzB2HxL8=";
    }
    => «derivation BerkeleyMono-Regular.ttf»
    ```
    :::
  */
  fetchBerkeleyMonoTtf =
    {
      file,
      hash,
    }:
    let
      url = "https://git.tenjin-dk.com/api/v1/repos/ashuramaru/berkeley-mono/raw/fonts/static/normal/${file}?ref=${berkeleyMonoRev}";
    in
    pkgs.stdenvNoCC.mkDerivation {
      name = file;
      nativeBuildInputs = [
        pkgs.cacert
        pkgs.curl
      ];
      impureEnvVars = lib.fetchers.proxyImpureEnvVars ++ [ "FORGEJO_FONTS_TOKEN" ];
      outputHashMode = "flat";
      outputHashAlgo = "sha256";
      outputHash = hash;
      preferLocalBuild = true;

      buildCommand = ''
        curl_cfg="$TMPDIR/forgejo-fonts.curl"
        if [[ -r ${lib.strings.escapeShellArg forgejoCurlConfig} ]]; then
          printf '%s\n' "$(tr -d '\r\n' < ${lib.strings.escapeShellArg forgejoCurlConfig})" > "$curl_cfg"
        elif [[ -n ''${FORGEJO_FONTS_TOKEN-} ]]; then
          printf 'header = "Authorization: token %s"\n' "$FORGEJO_FONTS_TOKEN" > "$curl_cfg"
        else
          echo "Missing Forgejo token at ${forgejoCurlConfig} (or FORGEJO_FONTS_TOKEN)" >&2
          exit 1
        fi

        curl --fail --location --silent --show-error \
          --config "$curl_cfg" \
          ${lib.strings.escapeShellArg url} \
          --output "$out"
      '';
    };

  regularTtf = fetchBerkeleyMonoTtf {
    file = "BerkeleyMono-Regular.ttf";
    hash = "sha256-WfecDDo0xj2v7N3XLnQAFoYOWvrNXrOajZTxzB2HxL8=";
  };

  boldTtf = fetchBerkeleyMonoTtf {
    file = "BerkeleyMono-Bold.ttf";
    hash = "sha256-I9GJkm6RnRUMQK0xz1bUTALPKYViaBvl8YXhE7BZqts=";
  };

  berkeleyMonoKmscon = pkgs.stdenvNoCC.mkDerivation {
    pname = "berkeley-mono-nfm-console";
    version = "2.004";
    dontUnpack = true;
    dontConfigure = true;

    nativeBuildInputs = [ pkgs.nerd-font-patcher ];

    buildPhase = ''
      runHook preBuild
      mkdir -p src patched
      ln -s ${regularTtf} src/BerkeleyMono-Regular.ttf
      ln -s ${boldTtf} src/BerkeleyMono-Bold.ttf
      printf '%s\0' src/*.ttf \
        | xargs -0 -P "$NIX_BUILD_CORES" -n 1 \
            nerd-font-patcher --complete --careful --mono --no-progressbars --outputdir patched
      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall
      install -Dm444 -t "$out/share/fonts/truetype/BerkeleyMono-NFM" patched/*.ttf
      runHook postInstall
    '';

    meta = {
      description = "Nerd-Font-patched Berkeley Mono Regular and Bold for kmscon/bootvine";
      homepage = "https://usgraphics.com/products/berkeley-mono";
      license = lib.licenses.unfree;
      platforms = lib.platforms.all;
    };
  };
in
{
  sops.secrets."forgejo/fonts_token" = { };

  sops.templates."forgejo-fonts.curl" = {
    group = "nixbld";
    mode = "0440";
    content = ''
      header = "Authorization: token ${config.sops.placeholder."forgejo/fonts_token"}"
    '';
  };

  nix.settings.extra-sandbox-paths = [
    "${forgejoCurlConfig}=${config.sops.templates."forgejo-fonts.curl".path}?"
  ];

  fonts.packages = [ berkeleyMonoKmscon ];

  # no black screen, bootvine+kmscon act unpredictable
  boot.initrd = {
    kernelModules = [
      "nvidia"
      "nvidia_modeset"
      "nvidia_drm"
    ];
    systemd.services.bootvine.after = [ "systemd-modules-load.service" ];
  };

  services.kmscon.config = {
    font-engine = "pango";
    font-name = "BerkeleyMono Nerd Font Mono";
    font-size = 20;
  };
}
