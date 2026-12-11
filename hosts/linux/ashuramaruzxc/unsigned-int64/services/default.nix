_: {
  imports = [
    ### --- networking --- ###
    ./forgejo/forgejo.nix
    ./mail/mail.nix
    ./nginx.nix
    ./tls.nix
    ### --- networking --- ###

    ### --- utilities --- ###
    ./ecoflow.nix
    ./fail2ban.nix
    ./freshrss.nix
    ./grafana.nix
    ./msmtp.nix # email
    ./vaultwarden.nix
    ### --- utilities --- ###

    ### --- media --- ###
    ./anki.nix
    ./games.nix
    ./immich.nix
    ./jellyfin.nix
    ./nextcloud.nix
    ./torrent.nix
    ### --- media --- ###

    ### --- database --- ###
    ./postgresql.nix
    ./redis.nix
    ### --- database --- ###
  ];
}
