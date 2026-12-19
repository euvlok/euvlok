from __future__ import annotations

import errno
import fcntl
import json
import os
import stat
import sys
import tempfile
from pathlib import Path
from typing import Any


def validate_plugin_name(name: str) -> str:
    if (
        not name
        or name in (".", "..")
        or "/" in name
        or "\\" in name
        or Path(name).name != name
    ):
        raise ValueError(f"Invalid Millennium plugin name: {name!r}")
    return name


def ensure_not_in_store(path: Path, store_dir: Path) -> Path:
    resolved = path.resolve()
    if resolved.is_relative_to(store_dir):
        raise ValueError(f"Refusing to modify Nix store path: {path}")
    return resolved


def write_atomic(target: Path, data: bytes, mode: int) -> None:
    target.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(
        dir=target.parent,
        prefix=f".{target.name}.",
    )
    tmp_path = Path(tmp_name)
    try:
        with os.fdopen(fd, "wb") as handle:
            handle.write(data)
            os.fchmod(handle.fileno(), mode)
        try:
            tmp_path.replace(target)
        except OSError as error:
            if error.errno != errno.EBUSY:
                raise
            target.write_bytes(data)
            os.chmod(target, mode)
    finally:
        tmp_path.unlink(missing_ok=True)


def read_json_object(path: Path) -> dict[str, Any]:
    if not path.exists():
        return {}
    raw = path.read_text(encoding="utf-8")
    if not raw.strip():
        return {}
    loaded = json.loads(raw)
    if not isinstance(loaded, dict):
        raise TypeError(f"Expected JSON object in {path}")
    return loaded


def file_mode_for_source(src: Path) -> int:
    src_mode = stat.S_IMODE(src.lstat().st_mode)
    return 0o755 if (src_mode & 0o111) else 0o644


def copy_if_changed(src: Path, dst: Path) -> None:
    desired_mode = file_mode_for_source(src)
    content = src.read_bytes()
    if dst.is_symlink():
        dst.unlink()
    elif dst.is_dir():
        raise IsADirectoryError(f"Expected file at {dst}, found directory")
    elif dst.exists():
        dst_stat = dst.lstat()
        if (
            stat.S_ISREG(dst_stat.st_mode)
            and stat.S_IMODE(dst_stat.st_mode) == desired_mode
            and dst_stat.st_size == len(content)
            and dst.read_bytes() == content
        ):
            return
    write_atomic(dst, content, desired_mode)


def prune_empty_parents(start: Path, stop: Path) -> None:
    current = start
    while current != stop and current.is_relative_to(stop):
        try:
            current.rmdir()
        except OSError:
            break
        current = current.parent


def remove_tracked_files(plugin_dir: Path, rel_paths: list[str]) -> None:
    if not plugin_dir.exists() or plugin_dir.is_symlink():
        return
    for rel in rel_paths:
        target = plugin_dir / rel
        if target.is_symlink() or target.is_file():
            target.unlink(missing_ok=True)
            prune_empty_parents(target.parent, plugin_dir)


def sync_single_plugin(
    plugin_dir: Path,
    source_dir: Path,
    previous_files: list[str],
    store_dir: Path,
) -> list[str]:
    if plugin_dir.is_symlink() or plugin_dir.is_file():
        plugin_dir.unlink()
    plugin_dir.mkdir(parents=True, exist_ok=True)
    ensure_not_in_store(plugin_dir, store_dir)

    deployed: list[str] = []
    for root, dirs, files in os.walk(source_dir, followlinks=False):
        dirs.sort()
        files.sort()
        rel_root = Path(root).relative_to(source_dir)
        for filename in files:
            rel_path = (rel_root / filename).as_posix()
            src_file = Path(root) / filename
            dst_file = plugin_dir / rel_path
            copy_if_changed(src_file, dst_file)
            deployed.append(rel_path)

    stale = sorted(set(previous_files) - set(deployed))
    remove_tracked_files(plugin_dir, stale)
    return deployed


def sync_writable_plugins(
    plugins_dir: Path,
    writable_plugins: list[dict[str, str]],
    previous_writable: dict[str, list[str]],
    store_dir: Path,
) -> dict[str, list[str]]:
    plugins_dir.mkdir(parents=True, exist_ok=True)
    ensure_not_in_store(plugins_dir, store_dir)

    next_writable: dict[str, list[str]] = {}
    for entry in writable_plugins:
        name = validate_plugin_name(entry["name"])
        source = Path(entry["source"])
        if not source.is_dir():
            raise FileNotFoundError(
                f"Millennium plugin source is not a directory: {source}"
            )
        next_writable[name] = sync_single_plugin(
            plugins_dir / name,
            source,
            previous_writable.get(name, []),
            store_dir,
        )

    for removed_name, tracked_files in previous_writable.items():
        if removed_name in next_writable:
            continue
        name = validate_plugin_name(removed_name)
        plugin_dir = plugins_dir / name
        remove_tracked_files(plugin_dir, tracked_files)
        if plugin_dir.is_dir() and not plugin_dir.is_symlink():
            try:
                plugin_dir.rmdir()
            except OSError:
                pass

    return next_writable


def deep_merge(target: dict[str, Any], patch: dict[str, Any]) -> None:
    for key, value in patch.items():
        if isinstance(value, dict) and isinstance(target.get(key), dict):
            deep_merge(target[key], value)
        else:
            target[key] = value


def sync_config(
    config_path: Path,
    settings: dict[str, Any],
    desired_enabled: list[str],
    previous_enabled: list[str],
    store_dir: Path,
) -> None:
    target = ensure_not_in_store(config_path, store_dir)
    if (
        not target.exists()
        and not settings
        and not desired_enabled
        and not previous_enabled
    ):
        return

    target.parent.mkdir(parents=True, exist_ok=True)
    lock_path = target.with_name(f".{target.name}.lock")
    with lock_path.open("a", encoding="utf-8") as lock_handle:
        fcntl.flock(lock_handle, fcntl.LOCK_EX)
        existing_mode = (
            stat.S_IMODE(target.stat().st_mode) if target.exists() else 0o644
        )
        previous_text = (
            target.read_text(encoding="utf-8") if target.exists() else ""
        )
        config_data = (
            json.loads(previous_text) if previous_text.strip() else {}
        )
        if not isinstance(config_data, dict):
            raise TypeError(f"Expected JSON object in {target}")

        deep_merge(config_data, settings)

        if desired_enabled or previous_enabled:
            plugins_section = config_data.get("plugins")
            if not isinstance(plugins_section, dict):
                plugins_section = {}
                config_data["plugins"] = plugins_section
            raw_enabled = plugins_section.get("enabledPlugins")
            current_enabled = (
                [item for item in raw_enabled if isinstance(item, str)]
                if isinstance(raw_enabled, list)
                else []
            )
            retired = set(previous_enabled) - set(desired_enabled)
            merged_enabled = [
                name for name in current_enabled if name not in retired
            ]
            for name in desired_enabled:
                if name not in merged_enabled:
                    merged_enabled.append(name)
            plugins_section["enabledPlugins"] = merged_enabled

        rendered = json.dumps(config_data, indent=2, ensure_ascii=False) + "\n"
        if rendered != previous_text:
            write_atomic(target, rendered.encode("utf-8"), existing_mode)


def main(spec_path: str) -> None:
    spec = read_json_object(Path(spec_path))
    store_dir = Path(spec["storeDir"]).resolve()
    plugins_dir = Path(spec["pluginsDir"])
    config_path = Path(spec["configPath"])
    state_path = ensure_not_in_store(Path(spec["statePath"]), store_dir)

    state_path.parent.mkdir(parents=True, exist_ok=True)
    lock_path = state_path.with_name(f".{state_path.name}.lock")
    with lock_path.open("a", encoding="utf-8") as lock_handle:
        fcntl.flock(lock_handle, fcntl.LOCK_EX)
        previous_state = read_json_object(state_path)
        prev_writable_raw = previous_state.get("writablePlugins", {})
        prev_writable: dict[str, list[str]] = (
            {
                key: [item for item in value if isinstance(item, str)]
                for key, value in prev_writable_raw.items()
                if isinstance(key, str) and isinstance(value, list)
            }
            if isinstance(prev_writable_raw, dict)
            else {}
        )
        prev_enabled_raw = previous_state.get("enabledPlugins", [])
        prev_enabled = (
            [item for item in prev_enabled_raw if isinstance(item, str)]
            if isinstance(prev_enabled_raw, list)
            else []
        )

        desired_enabled = [
            validate_plugin_name(name) for name in spec["enabledPlugins"]
        ]
        next_writable = sync_writable_plugins(
            plugins_dir,
            spec["writablePlugins"],
            prev_writable,
            store_dir,
        )
        sync_config(
            config_path,
            spec["settings"],
            desired_enabled,
            prev_enabled,
            store_dir,
        )

        next_state = {
            "writablePlugins": next_writable,
            "enabledPlugins": desired_enabled,
        }
        rendered_state = (
            json.dumps(next_state, indent=2, ensure_ascii=False) + "\n"
        )
        previous_state_text = (
            state_path.read_text(encoding="utf-8")
            if state_path.exists()
            else ""
        )
        if rendered_state != previous_state_text:
            write_atomic(state_path, rendered_state.encode("utf-8"), 0o644)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(f"Usage: {sys.argv[0]} <spec.json>")
    main(sys.argv[1])
