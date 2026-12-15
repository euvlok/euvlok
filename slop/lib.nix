let
  askSystemCommands = [
    "sudo"
    "rm"
    "rmdir"
    "unlink"
  ];

  askVcsCommands = [
    "git commit"
    "git push"
    "git send-pack"
    "git-push"
    "git-send-pack"
    "git lfs push"
    "jj git push"
    "jj gerrit upload"
    "git reset"
    "git restore"
    "git clean"
    "git checkout"
    "git switch"
    "git rebase"
    "git merge"
    "git cherry-pick"
    "git stash"
  ];

  /**
    Build Antigravity `deny` permission rules for credential files, browser and
    keychain stores, and destructive shell commands.

    `read_file(...)` denies both read and write in Antigravity's permission
    engine.
  */
  mkAntigravityDenyRules =
    {
      directory,
      isDarwin ? false,
      isLinux ? false,
    }:
    let
      workspaceEnvFiles = [
        ".env"
        ".env.local"
        ".env.development"
        ".env.development.local"
        ".env.production"
        ".env.production.local"
        ".env.test"
        ".env.test.local"
      ];
      credentialPaths = [
        "${directory}/.ssh"
        "${directory}/.gnupg"
        "${directory}/.aws"
        "${directory}/.kube"
        "${directory}/.netrc"
        "${directory}/.git-credentials"
        "${directory}/.npmrc"
        "${directory}/.pypirc"
        "${directory}/.docker/config.json"
        "${directory}/.config/gh"
        "${directory}/.config/glab-cli"
        "${directory}/.config/rbw"
        "${directory}/.config/sops"
      ];
      darwinSecretPaths =
        if isDarwin then
          [
            "${directory}/Library/Keychains"
            "${directory}/Library/Cookies"
            "${directory}/Library/Safari"
            "${directory}/Library/Application Support/Bitwarden"
            "${directory}/Library/Application Support/rbw"
            "${directory}/Library/Application Support/BraveSoftware"
            "${directory}/Library/Application Support/Chromium"
            "${directory}/Library/Application Support/Firefox"
            "${directory}/Library/Application Support/Google/Chrome"
            "${directory}/Library/Application Support/Vivaldi"
            "${directory}/Library/Application Support/Zen"
            "${directory}/Library/Application Support/com.operasoftware.Opera"
            "${directory}/Library/Application Support/net.imput.helium"
          ]
        else
          [ ];
      linuxSecretPaths =
        if isLinux then
          [
            "${directory}/.local/share/keyrings"
            "${directory}/.mozilla/firefox"
            "${directory}/.zen"
            "${directory}/.config/google-chrome"
            "${directory}/.config/chromium"
            "${directory}/.config/BraveSoftware"
            "${directory}/.config/vivaldi"
            "${directory}/.config/Bitwarden"
          ]
        else
          [ ];
      destructiveCommands = [
        ''regex:rm\s+-[a-zA-Z]*[rf][a-zA-Z]*\s+(/|~|\$HOME)(\s|$)''
        "dd"
        "mkfs"
        ''regex:mkfs\.[a-z0-9]+(\s|$)''
        "shutdown"
        "reboot"
        "halt"
        "poweroff"
      ]
      ++ (if isDarwin then [ ''regex:diskutil\s+erase\w*(\s|$)'' ] else [ ]);
    in
    map (path: "read_file(${path})") (
      workspaceEnvFiles ++ credentialPaths ++ darwinSecretPaths ++ linuxSecretPaths
    )
    ++ map (command: "command(${command})") destructiveCommands;

  /**
    Write a standalone Python script using Python 3.15 on the host

    Intended for helpers that rely only on the Python standard library without
    extra packages.

    # Inputs

    `pkgs`
    : Nixpkgs with Python 3.15 on both the build and host platforms

    `name`
    : Store file name without a slash

    `options`
    : Nixpkgs Python writer options. Pass `{ }` for no libraries and the
      default lint check

    `source`
    : Python source code string or path

    # Type
    ```
    writePython315 :: AttrSet -> String -> AttrSet -> (String | Path) -> Derivation
    ```

    # Examples
    :::{.example}
    ## `writePython315` usage example
    ```nix
    writePython315 pkgs "hello" { } "print('hello')"
    => executable /nix/store/…-hello that prints hello
    ```
    :::
  */
  writePython315 =
    pkgs:
    pkgs.writers.makePythonWriter pkgs.python315 pkgs.python315.pkgs pkgs.buildPackages.python315.pkgs;

  /**
    Mark each leaf of a settings tree as an overridable module default

    # Inputs

    `lib`
    : Nixpkgs library

    `settings`
    : Settings attrset whose nested attrsets are traversed down to their leaves

    # Type
    ```
    mkSettingsDefaults :: Lib -> AttrSet -> AttrSet
    ```

    # Examples
    :::{.example}
    ## `mkSettingsDefaults` usage example
    ```nix
    mkSettingsDefaults lib { tui.show_tooltips = false; }
    => { tui.show_tooltips = lib.modules.mkDefault false; }
    ```
    :::
  */
  mkSettingsDefaults = lib: lib.attrsets.mapAttrsRecursive (_: lib.modules.mkDefault);

  /**
    Build an option type for shell-exported environment overrides

    # Inputs

    `lib`
    : Nixpkgs library

    # Type
    ```
    posixEnvType :: Lib -> OptionType
    ```

    # Examples
    :::{.example}
    ## `posixEnvType` usage example
    ```nix
    (posixEnvType lib).check { FOO = "1"; BAR = null; }
    => true
    ```
    :::
  */
  posixEnvType =
    lib:
    lib.types.addCheck (lib.types.attrsOf (lib.types.nullOr lib.types.str)) (
      variables: lib.lists.all lib.strings.isValidPosixName (lib.attrsets.attrNames variables)
    );

  /**
    Wrap a package executable to export static environment variables

    # Inputs

    `args` (attribute set)
    : `lib` (required)
      : Nixpkgs library

      `pkgs` (required)
      : Nixpkgs package set providing `symlinkJoin` and `makeBinaryWrapper`

      `name` (required)
      : Derivation name for the joined wrapper package

      `package` (required)
      : Wrapped package whose output tree and `meta` are preserved

      `program` (optional, default: `package.meta.mainProgram or name`)
      : Executable name under `$out/bin/` to wrap

      `environment` (required)
      : Attrset of `NAME = value` strings exported with `--set`

    # Type
    ```
    wrapWithEnv :: AttrSet -> Derivation
    ```

    # Examples
    :::{.example}
    ## `wrapWithEnv` usage example
    ```nix
    wrapWithEnv {
      inherit lib pkgs;
      name = "demo-euvlok";
      package = pkgs.hello;
      environment = { FOO = "1"; };
    }
    => derivation wrapping hello with FOO=1
    ```
    :::
  */
  wrapWithEnv =
    {
      lib,
      pkgs,
      name,
      package,
      program ? package.meta.mainProgram or name,
      environment,
    }:
    pkgs.symlinkJoin {
      inherit name;
      version = package.version or "";
      paths = [ package ];
      nativeBuildInputs = [ pkgs.makeBinaryWrapper ];
      postBuild = lib.strings.optionalString (environment != { }) ''
        wrapProgram "$out/bin/"${lib.strings.escapeShellArg program} ${
          lib.strings.concatMapAttrsStringSep " " (
            envName: value:
            lib.strings.escapeShellArgs [
              "--set"
              envName
              value
            ]
          ) environment
        }
      '';
      meta = (package.meta or { }) // {
        mainProgram = program;
      };
    };
in
{
  mcpTransport =
    server:
    {
      type = if server ? url then "http" else "stdio";
    }
    // server;

  inherit
    askSystemCommands
    askVcsCommands
    mkAntigravityDenyRules
    mkSettingsDefaults
    posixEnvType
    wrapWithEnv
    writePython315
    ;
}
