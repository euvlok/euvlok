{ config, lib, ... }:
let
  hook = lib.options.mkOption {
    type = lib.types.lines;
    default = "";
    internal = true;
  };
in
{
  options = {
    system.activationScripts = {
      setup-homebrew.text = hook;
      homebrew.text = hook;
    };
    # nix-homebrew only sets nix-darwin's INSTALLING_HOMEBREW flag here
    system.checks.text = lib.options.mkSinkUndeclaredOptions { };
    programs.fish.interactiveShellInit = hook;
  };

  config = {
    environment.files."fish/conf.d/nix-homebrew.fish".text = config.programs.fish.interactiveShellInit;

    # nix-homebrew installs the prefix before the first bundle can be checked
    system.activation.steps.homebrew = {
      checks = lib.modules.mkMerge [
        (lib.modules.mkBefore "if [[ -x ${lib.strings.escapeShellArg config.homebrew.prefix}/bin/brew ]]; then")
        (lib.modules.mkAfter "fi")
      ];
      text = lib.modules.mkBefore config.system.activationScripts.homebrew.text;
    };
  };
}
