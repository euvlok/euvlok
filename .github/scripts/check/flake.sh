#!/usr/bin/env bash
set -euo pipefail

# Keep shared builds and host evaluations independently runnable in CI
selection="${1:-all}"
case "${selection}" in
  all | shared) ;;
  host)
    if [[ $# != 2 || -z "$2" ]]; then
      echo "Usage: $0 [all|shared|host NAME]" >&2
      exit 2
    fi
    ;;
  *)
    echo "Usage: $0 [all|shared|host NAME]" >&2
    exit 2
    ;;
esac

project_root="$(git rev-parse --show-toplevel)"
native_system="$(nix config show system)"

check_shared() (
  check_dir="$(mktemp -d)"
  trap 'rm -rf "${check_dir}"' EXIT

  # Use the checkout's tracked source and existing lock without a wrapper lock
  nix flake prefetch --json --out-link "${check_dir}/project-source" "${project_root}" |
    jq -e --arg system "${native_system}" \
      '{project: "path:\(.storePath)?narHash=\(.hash | @uri)", system: $system}' \
      >"${check_dir}/project.json"

  cat >"${check_dir}/flake.nix" <<'NIX'
{
  outputs =
    _:
    let
      settings = builtins.fromJSON (builtins.readFile ./project.json);
      project = builtins.getFlake settings.project;
      perSystemOutputs = [
        "apps"
        "checks"
        "devShells"
        "formatter"
        "legacyPackages"
        "packages"
      ];
    in
    builtins.mapAttrs (
      output: value:
      if builtins.elem output perSystemOutputs then
        builtins.intersectAttrs { ${settings.system} = null; } value
      else
        value
    ) (builtins.removeAttrs project.outputs [
      "nixosConfigurations"
      "darwinConfigurations"
      "nixosBuilds"
      "hostChecks"
      "hostChecksBySystem"
    ]);
}
NIX

  echo '::group::Shared flake outputs'
  nix flake check "path:${check_dir}"
  echo '::endgroup::'
)

check_host() {
  local host="$1" system="$2" drv_path
  echo "::group::Host ${host} (${system})"
  # Unlike flake check --no-build, eval can materialize sources on a cold store
  drv_path="$(nix eval --raw --no-eval-cache --no-update-lock-file \
    --option eval-cores 1 --option allow-import-from-derivation false \
    "${project_root}#hostChecksBySystem.${system}.${host}")"
  printf '%s\n' "${drv_path}"
  echo '::endgroup::'
}

check_hosts() {
  local name="${1:-}" hosts host system
  hosts="$(nix eval --json --no-update-lock-file --option eval-cores 1 \
    "${project_root}#hostMetadata" |
    jq -r --arg system "${native_system}" --arg name "${name}" '
      to_entries[] |
      select(if $name == "" then .value.system == $system else .key == $name end) |
      [.key, .value.system] | @tsv
    ')"
  if [[ -n "${name}" && -z "${hosts}" ]]; then
    echo "Unknown host: ${name}" >&2
    return 1
  fi

  # Release one host’s evaluator heap before starting the next
  while IFS=$'\t' read -r host system; do
    [[ -n "${host}" ]] || continue
    check_host "${host}" "${system}"
  done <<<"${hosts}"
}

case "${selection}" in
  all)
    check_shared
    check_hosts
    ;;
  shared) check_shared ;;
  host) check_hosts "$2" ;;
esac
