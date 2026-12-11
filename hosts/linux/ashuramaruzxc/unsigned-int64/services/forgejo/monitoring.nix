{
  config,
  euvlokData,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.forgejo;
  tokenFile = "${cfg.customDir}/conf/metrics_token";
  datasourceUid = "forgejo-prometheus";
in
{
  services.forgejo = {
    settings.metrics = {
      ENABLED = true;
      ENABLE_ISSUE_BY_LABEL = false;
      ENABLE_ISSUE_BY_REPOSITORY = false;
    };
    secrets.metrics.TOKEN = tokenFile;
  };
  systemd.services.forgejo-secrets.script = lib.modules.mkAfter ''
    if [ ! -s '${tokenFile}' ]; then
      ${lib.meta.getExe pkgs.openssl} rand -hex 32 > '${tokenFile}.tmp'
      mv '${tokenFile}.tmp' '${tokenFile}'
    fi
  '';
  systemd.services.prometheus = {
    after = [ "forgejo-secrets.service" ];
    requires = [ "forgejo-secrets.service" ];
    serviceConfig.LoadCredential = [ "forgejo-metrics:${tokenFile}" ];
    preStart = ''
      ${lib.meta.getExe' config.services.prometheus.package.cli "promtool"} check config /etc/prometheus/prometheus.yaml
    '';
  };
  # Credential paths exist only in the service namespace; preStart validates them.
  services.prometheus.checkConfig = "syntax-only";
  services.prometheus.enableReload = true;
  services.prometheus.scrapeConfigs = [
    {
      job_name = "forgejo";
      scheme = "http";
      metrics_path = "/metrics";
      scrape_interval = "30s";
      bearer_token_file = "/run/credentials/prometheus.service/forgejo-metrics";
      static_configs = [
        { targets = [ "127.0.0.1:${toString cfg.settings.server.HTTP_PORT}" ]; }
      ];
    }
  ];
  services.grafana.provision = {
    datasources.settings.datasources = [
      {
        name = "Forgejo Prometheus";
        uid = datasourceUid;
        type = "prometheus";
        access = "proxy";
        url = "https://${config.services.grafana.settings.server.domain}/prometheus";
        jsonData.timeInterval = "30s";
        editable = false;
      }
    ];
    dashboards.settings.providers = [
      {
        name = "forgejo";
        folder = "Forgejo";
        type = "file";
        # Preserve dashboard history when the Nix store path changes
        disableDeletion = true;
        options.path = "${euvlokData + "/grafana/forgejo"}";
      }
    ];
  };
}
