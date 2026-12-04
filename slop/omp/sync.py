import argparse
import json
import subprocess
from pathlib import Path


def discover_skill_directories(roots: list[Path]) -> set[str]:
    # rglob ignores missing roots and does not recurse into symlinked dirs
    return {
        str(skill_file.parent.parent.resolve())
        for root in roots
        for skill_file in root.rglob("SKILL.md")
        if skill_file.is_file()
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--omp", required=True)
    parser.add_argument("--settings", type=Path, required=True)
    parser.add_argument("--skill-root", type=Path, action="append", default=[])
    args = parser.parse_args()

    settings = json.loads(args.settings.read_text())
    directories = set(settings.get("skills.customDirectories", []))
    directories.update(discover_skill_directories(args.skill_root))
    settings["skills.customDirectories"] = sorted(directories)
    for key, value in settings.items():
        command_value = value if isinstance(value, str) else json.dumps(value)
        subprocess.run(
            [args.omp, "config", "set", key, command_value],
            check=True,
            timeout=30,
        )


if __name__ == "__main__":
    main()
