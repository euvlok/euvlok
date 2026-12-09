import gzip
import subprocess
import xml.etree.ElementTree as ET
from io import BytesIO

REPO_NS = {"r": "http://linux.duke.edu/metadata/repo"}
PKG_NS = {"p": "http://linux.duke.edu/metadata/common"}


# urllib requests are rejected by this endpoint, so retain curl
def fetch_bytes(url: str) -> bytes:
    return subprocess.check_output(
        [
            "curl",
            "--fail",
            "--silent",
            "--show-error",
            "--location",
            "--connect-timeout",
            "10",
            "--max-time",
            "60",
            url,
        ],
        timeout=65,
    )


def latest_arch_version(arch: str) -> str:
    base = f"https://persistent.oaistatic.com/codex-app-prod/linux/rpm/{arch}/"
    index = ET.fromstring(fetch_bytes(base + "repodata/repomd.xml"))
    location = index.find("r:data[@type='primary']/r:location", REPO_NS)
    if location is None or "href" not in location.attrib:
        raise SystemExit(f"Missing primary metadata location for {arch}")
    # Stream gzip decompression without buffering the uncompressed XML
    with gzip.GzipFile(
        fileobj=BytesIO(fetch_bytes(base + location.attrib["href"]))
    ) as metadata:
        packages = ET.parse(metadata).getroot()
    releases = [
        version_el.attrib["ver"]
        for pkg in packages
        if pkg.findtext("p:name", namespaces=PKG_NS) == "chatgpt"
        and (version_el := pkg.find("p:version", PKG_NS)) is not None
        and "ver" in version_el.attrib
    ]
    if not releases:
        raise SystemExit(f"No ChatGPT releases found for {arch}")
    return max(releases, key=lambda ver: tuple(map(int, ver.split("."))))


def main() -> None:
    versions = [latest_arch_version(arch) for arch in ("x86_64", "aarch64")]
    if len(set(versions)) != 1:
        raise SystemExit(
            "ChatGPT Linux architectures have different latest versions"
        )
    print(versions[0])


if __name__ == "__main__":
    main()
