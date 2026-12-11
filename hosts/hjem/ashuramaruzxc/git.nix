{
  config,
  lib,
  pkgs,
  ...
}:
let
  # GUI applications may inherit Apple's agent socket instead of the configured agent.
  sshCommand =
    if pkgs.stdenv.hostPlatform.isDarwin then
      lib.meta.getExe (
        pkgs.writeShellApplication {
          name = "git-nix-ssh";
          meta.mainProgram = "git-nix-ssh";
          # SSH still runs if the agent initialization fails
          bashOptions = [ ];
          text = ''
            ${lib.strings.optionalString config.services.ssh-agent.enable ''
              if [ -z "$SSH_AUTH_SOCK" ] || [ -z "$SSH_CONNECTION" ]; then
                # shellcheck disable=SC2155
                ${config.services.ssh-agent.init}
              fi
            ''}
            exec ${lib.meta.getExe config.programs.ssh.package} "$@"
          '';
        }
      )
    else
      lib.meta.getExe config.programs.ssh.package;
  personalIdentity = {
    name = "ashuramaruzxc";
    email = "ashuramaru@tenjin-dk.com";
    signingkey = "409D201E94508732A49ED0FC6BDAF874006808DF";
  };
  gitFile =
    name: value: toString ((pkgs.formats.gitIni { listsAsDuplicateKeys = true; }).generate name value);
  workKey = "${config.directory}/.ssh/id_ed25519_sk_work";
  workIdentity = {
    name = "Maria Holovata";
    email = "m.holovata@ukrinfosystems.ua";
  };
  workSshConfig = pkgs.writeText "git-work-ssh-config" ''
    Host github.com
      HostName ssh.github.com
      Port 443
      User git

    Host *
      IdentityFile "${workKey}"
      IdentitiesOnly yes
  '';
in
{
  imports = [ ../../../modules/hjem/cli/jujutsu.nix ];

  euvlok.home.jujutsu.enable = true;

  rum.programs.git = {
    enable = true;
    settings = {
      core.sshCommand = "${sshCommand}";
      # Include the personal identity first so the conditional work identity wins
      include.path = gitFile "personal.gitconfig" { user = personalIdentity; };
      includeIf."gitdir:~/Documents/work/".path = gitFile "work.gitconfig" {
        user = workIdentity // {
          signingKey = workKey;
          useConfigOnly = true;
        };
        gpg.format = "ssh";
        commit.gpgSign = true;
        core.sshCommand = "${sshCommand} -F ${workSshConfig}";
      };
      commit.gpgsign = true;
      gpg.format = "openpgp";
      filter.lfs = {
        clean = "git-lfs clean -- %f";
        smudge = "git-lfs smudge -- %f";
        process = "git-lfs filter-process";
        required = true;
      };
      alias.lg = "log --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
    };
  };
  programs = {
    gh.gitCredentialHelper.enable = true;
    gh.settings.git_protocol = "ssh";
    jujutsu.settings = {
      user = {
        inherit (personalIdentity) name email;
      };
      signing = {
        behavior = "own";
        backend = "gpg";
        key = personalIdentity.signingkey;
      };
      git.colocate = true;
      "--scope" = [
        {
          "--when".repositories = [ "${config.directory}/Documents/work" ];
          user = workIdentity;
          signing = {
            backend = "ssh";
            key = workKey;
          };
        }
      ];
    };
    git-credential-oauth.enable = true;
  };
}
