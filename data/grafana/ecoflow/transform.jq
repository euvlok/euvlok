$changes[0] as $c
| walk(
    if type == "object" then
      if .type? == "prometheus" and has("uid") then
        .uid = $datasourceUid
      elif has("targets") then
        (.id | tostring) as $id
        | .targets |= map(
            select($id != "67" or (.refId | IN("A", "B", "E", "G")))
            | .expr = ($c.queries[$id][.refId] // error("Unmapped EcoFlow target: " + $id + "/" + .refId))
            | del(.exemplar)
          )
      else . end
    else . end
  )
| del(.__inputs, .__elements, .__requires)
| . += {
    id: null,
    uid: "ecoflow-delta-2",
    title: "EcoFlow DELTA 2",
    description: "DELTA 2 telemetry",
    editable: false,
    version: 2,
    timezone: "browser"
  }
| .tags += ["ecolinker"]
| .links += [{title: "Original EcoFlow dashboard", type: "link", url: "https://grafana.com/grafana/dashboards/17812-ecoflow/", targetBlank: true}]
| .templating.list |= map(
    if .name == "device" then
      .current = {}
      | .options = []
      | .definition = $c.deviceQuery
      | .query.query = $c.deviceQuery
    else . end
  )
| walk(
    if type == "object" and has("gridPos") then
      if .id == 46 then
        .description = "Exporter availability. This does not confirm that the device is online or that its last REST request succeeded."
        | .fieldConfig.defaults.mappings[0].options["0"].text = "Exporter down"
        | .fieldConfig.defaults.mappings[0].options["1"].text = "Exporter up"
      elif .id == 65 then
        .title = "Battery current balance"
      elif .id == 67 then
        .title = "Solar energy"
        | .description = "Solar charge from the device cumulative Wh counter, with counter resets handled."
        | .targets |= map(.legendFormat = ({A: "Selected range", B: "24 hours", E: "7 days", G: "30 days"}[.refId]))
      elif .id == 69 then
        .title = "Battery / solar power"
      elif .id == 59 then
        .title = "REST polling"
      elif .id == 48 then
        .title = "Time since last REST poll attempt"
        | .description = "Collector scheduling activity; failed API requests also count as attempts."
        | .fieldConfig.defaults.unit = "s"
        | .targets[0].legendFormat = "{{device}} poll age"
      else . end
    else . end
  )
