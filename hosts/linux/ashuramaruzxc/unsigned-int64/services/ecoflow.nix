{
  config,
  euvlokData,
  lib,
  pkgs,
  ...
}:
let
  datasourceUid = "ecoflow-prometheus";
  ecolinkerPort = "7660";
  source = pkgs.fetchurl {
    url = "https://grafana.com/api/dashboards/17812/revisions/9/download";
    hash = "sha256-69RuK4QEqGOvUU/5ms/TB72zlsPqhiRufHLicOn6Vsw=";
    name = "ecoflow-17812-revision-9.json";
  };
  dashboard = pkgs.runCommand "ecoflow-dashboards" { nativeBuildInputs = [ pkgs.jq ]; } ''
    mkdir -p "$out"
    jq --arg datasourceUid ${lib.strings.escapeShellArg datasourceUid} \
      --slurpfile changes ${euvlokData + "/grafana/ecoflow/queries.json"} \
      -f ${euvlokData + "/grafana/ecoflow/transform.jq"} \
      ${source} > "$out/ecoflow-delta-2.json"
  '';
in
{
  sops.secrets."ecoflow/ecolinker_env".restartUnits = [ "ecolinker.service" ];

  services.ecolinker = {
    enable = true;
    environmentFiles = [ config.sops.secrets."ecoflow/ecolinker_env".path ];
    environment = {
      TZ = config.time.timeZone;
      ECOFLOW_URL = "https://api-e.ecoflow.com";
      ECOFLOW_MQTT_ENABLED = "false";
      SERVER_LISTEN = "127.0.0.1";
      SERVER_PORT = ecolinkerPort;
      PROMETHEUS_ENABLED = "true";
      PROMETHEUS_LISTEN = "127.0.0.1";
      PROMETHEUS_PORT = ecolinkerPort;
      DB_POSTGRES_HOST = "/run/postgresql";
      DB_POSTGRES_PORT = toString config.services.postgresql.settings.port;
      DB_POSTGRES_NAME = "ecolinker";
      DB_POSTGRES_USER = "ecolinker";
      DB_POSTGRES_TZ = config.time.timeZone;
      DB_POSTGRES_PASSWORD = "unused-local-socket";
    };
  };

  systemd.services.ecolinker = {
    after = [
      "network-online.target"
      "postgresql.target"
    ];
    wants = [ "network-online.target" ];
    requires = [ "postgresql.target" ];
    serviceConfig = {
      Restart = "on-failure";
      RestartSec = "10s";
    };
  };

  environment.systemPackages = [ config.services.ecolinker.package ];

  services.grafana.provision = {
    datasources.settings.datasources = [
      {
        name = "EcoFlow Prometheus";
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
        name = "ecoflow";
        folder = "Energy";
        type = "file";
        # Preserve dashboard history when the Nix store path changes
        disableDeletion = true;
        options.path = dashboard;
      }
    ];
  };
}
