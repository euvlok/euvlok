{
  lib,
  stdenvNoCC,
  nix-update-script,
  writeShellApplication,
  curl,
  python315,
}:

writeShellApplication {
  name = "chatgpt-update";
  meta.mainProgram = "chatgpt-update";
  runtimeInputs = [ curl ];
  text = ''
    export NIXPKGS_ALLOW_UNFREE=1
    version=$(${lib.meta.getExe python315} - <<'PY'
    import gzip
    import subprocess
    import xml.etree.ElementTree as ET
    from io import BytesIO


    # urllib requests are rejected by this endpoint, so retain curl
    def get(url):
        return subprocess.check_output(
            ["curl", "--fail", "--silent", "--show-error", "--location", url]
        )


    versions = []
    repo_ns = {"r": "http://linux.duke.edu/metadata/repo"}
    pkg_ns = {"p": "http://linux.duke.edu/metadata/common"}
    for arch in ("x86_64", "aarch64"):
        base = f"https://persistent.oaistatic.com/codex-app-prod/linux/rpm/{arch}/"
        index = ET.fromstring(get(base + "repodata/repomd.xml"))
        location = index.find("r:data[@type='primary']/r:location", repo_ns)
        # Parse incrementally without a full decompressed byte buffer
        with gzip.GzipFile(
            fileobj=BytesIO(get(base + location.attrib["href"]))
        ) as metadata:
            packages = ET.parse(metadata).getroot()
        releases = (
            p.find("p:version", pkg_ns).attrib["ver"]
            for p in packages
            if p.findtext("p:name", namespaces=pkg_ns) == "chatgpt"
        )
        versions.append(max(releases, key=lambda v: tuple(map(int, v.split(".")))))
    if len(set(versions)) != 1:
        raise SystemExit("ChatGPT Linux architectures have different latest versions")
    print(versions[0])
    PY
    )
    exec ${
      lib.strings.escapeShellArgs (nix-update-script {
        attrPath = "chatgpt.unwrapped";
        extraArgs = [
          "--flake"
          "--format"
          "--override-filename=slop/chatgpt/rpm.nix"
          "--system=${stdenvNoCC.buildPlatform.system}"
          "--subpackage=updateSources.x86_64-linux"
          "--subpackage=updateSources.aarch64-linux"
        ];
      })
    } --version="$version" "$@"
  '';
}
