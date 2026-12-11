{ lib, pkgs }:
{
  profile,
  package,
  appName,
}:
let
  inherit (profile) search;
  ordered = lib.unique (
    search.order
    ++ lib.attrNames search.engines
    ++ lib.filter (x: x != null) [
      search.default
      search.privateDefault
    ]
  );
  engine =
    index: id:
    let
      input = search.engines.${id} or { };
      custom = input ? urls;
      icons = (input.iconMapObj or { }) // lib.optionalAttrs (input ? icon) { "16" = input.icon; };
    in
    {
      inherit id;
      _isAppProvided = !custom;
      _metaData =
        (input.metaData or { }) // lib.optionalAttrs (index <= lib.length search.order) { order = index; };
    }
    // lib.optionalAttrs custom {
      _name = input.name or id;
      _loadPath = "[hjem]/${id}";
      _urls = input.urls;
      _definedAliases = input.definedAliases or [ ];
      _iconMapObj = lib.mapAttrs (_: url: if lib.hasPrefix "/" url then "file://${url}" else url) icons;
    };
  document = {
    version = 12;
    engines = lib.imap1 engine ordered;
    metaData = {
      useSavedOrder = search.order != [ ];
    }
    // lib.optionalAttrs (search.default != null) {
      defaultEngineId = search.default;
      defaultEngineIdHash = "@normal@";
    }
    // lib.optionalAttrs (search.privateDefault != null) {
      privateDefaultEngineId = search.privateDefault;
      privateDefaultEngineIdHash = "@private@";
    };
  };
in
pkgs.runCommandLocal "search.json.mozlz4"
  {
    nativeBuildInputs = [
      pkgs.mozlz4a
      pkgs.openssl
    ];
    json = builtins.toJSON document;
    passAsFile = [ "json" ];
  }
  ''
    app=${lib.escapeShellArg appName}
    for ini in ${lib.escapeShellArg package}/lib/*/application.ini ${lib.escapeShellArg package}/Applications/*.app/Contents/Resources/application.ini; do
      if [[ -f $ini ]]; then
        app=$(sed -n 's/^Name=//p' "$ini" | head -1)
        break
      fi
    done
    # Gecko authenticates the default engine using the profile directory basename
    hash() {
      printf '%s' ${lib.escapeShellArg (baseNameOf profile.path)}"$1""By modifying this file, I agree that I am doing so only within $app itself, using official, user-driven search engine selection processes, and in a way which does not circumvent user consent. I acknowledge that any attempt to change this file from outside of $app is a malicious act, and will be responded to accordingly." | openssl dgst -sha256 -binary | base64
    }
    normal=$(hash ${lib.escapeShellArg (lib.defaultTo "" search.default)})
    private=$(hash ${lib.escapeShellArg (lib.defaultTo "" search.privateDefault)})
    sed -e "s|@normal@|$normal|g" -e "s|@private@|$private|g" "$jsonPath" > search.json
    mozlz4a search.json "$out"
  ''
