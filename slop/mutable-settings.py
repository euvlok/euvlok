import errno
import fcntl
import json
import os
import stat
import sys
import tempfile
from pathlib import Path

# Compare the snapshot again under the lock: the application itself does not
# have to participate in the activation lock


def state(path):
    try:
        info = path.stat()
    except FileNotFoundError:
        return None
    if not stat.S_ISREG(info.st_mode):
        raise ValueError(f"Not a regular settings file: {path}")
    return info.st_dev, info.st_ino, info.st_ctime_ns, info.st_size, info.st_mode


def update(dynamic, static):
    for key, value in static.items():
        if isinstance(value, dict) and isinstance(dynamic.get(key), dict):
            update(dynamic[key], value)
        else:
            dynamic[key] = value


def clear_omp_speech(profile):
    # Only retire the local models previously shipped in the shared profile.
    roles = profile.get("modelRoles", {})
    if roles.get("dictation") in (
        "local/fluid-speech-pro",
        "local/parakeet-tdt-0.6b-v2",
    ):
        del roles["dictation"]
    if roles.get("speech") == "local/phonon-31m":
        del roles["speech"]


def merge(dynamic, static, operation):
    if not isinstance(dynamic, dict) or not isinstance(static, dict):
        raise TypeError("Expected settings objects")
    if operation == "permissions":
        permissions = dynamic.setdefault("permissions", {})
        for key, rules in static.items():
            if rules:
                current = permissions.setdefault(key, [])
                if not isinstance(current, list):
                    raise ValueError(f"Expected a list in permissions.{key}")
                current.extend(rule for rule in rules if rule not in current)
    elif operation == "skills":
        paths = {entry["path"] for entry in static["entries"]}
        dynamic["entries"] = [
            entry
            for entry in dynamic.get("entries", [])
            if entry.get("path") not in paths
        ] + static["entries"]
    else:
        if operation == "omp" and dynamic:
            if not static["stt"]["enabled"]:
                clear_omp_speech(dynamic)
                presets = dynamic.get("modelPresets", {})
                for name in static["modelPresets"]:
                    if name in presets:
                        clear_omp_speech(presets[name])

            # An unset web role also selects Parallel by default.
            roles = dynamic.setdefault("modelRoles", {})
            if roles.get("web", "web/parallel") == "web/parallel":
                roles["web"] = static["modelRoles"]["web"]
            if roles.get("judge") == "openrouter/typesafe/jev-1.14":
                roles["judge"] = static["modelRoles"]["judge"]
            if roles.get("image") == "openai-codex/gpt-image-2":
                roles["image"] = static["modelRoles"]["image"]

            # Leave the rest of the active preset to omp, including omitted roles.
            static.pop("modelRoles", None)
            static.pop("defaultThinkingLevel", None)
        update(dynamic, static)
        if operation == "codex":
            # Codex rejects MCP entries containing a mixture of transports
            stdio = ["command", "args", "env", "env_vars", "cwd"]
            http = [
                "url",
                "bearer_token",
                "bearer_token_env_var",
                "http_headers",
                "env_http_headers",
                "http_headers_helper",
                "oauth",
                "oauth_resource",
                "auth",
            ]
            for name, server in static.get("mcp_servers", {}).items():
                keys = stdio if "url" in server else http if "command" in server else ()
                for key in keys:
                    dynamic["mcp_servers"][name].pop(key, None)
    return dynamic


def codec(fmt):
    if fmt == "yaml":
        import yaml

        return yaml.safe_load, lambda value: yaml.safe_dump(value, sort_keys=False)
    if fmt == "toml":
        import tomli_w
        import tomllib

        return tomllib.loads, tomli_w.dumps
    if fmt == "json5":
        import json5

        load = json5.loads
    else:
        load = json.loads
    return load, lambda value: json.dumps(value, indent=2, ensure_ascii=False) + "\n"


def main(fmt, operation, filename, source, store):
    load, dump = codec(fmt)
    static = json.loads(Path(source).read_text())
    display = Path(filename)
    target = display.resolve()
    if target.is_relative_to(store):
        raise ValueError(f"Refusing to edit a Nix store file: {display}")
    target.parent.mkdir(parents=True, exist_ok=True)
    with target.with_name(f".{target.name}.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        before = state(target)
        previous = target.read_text() if before else ""
        result = dump(
            merge(load(previous) if previous.strip() else {}, static, operation)
        )
        if result == previous:
            return
        descriptor, name = tempfile.mkstemp(
            dir=target.parent, prefix=f".{target.name}."
        )
        candidate = Path(name)
        try:
            with os.fdopen(descriptor, "w") as output:
                output.write(result)
                if before:
                    os.fchmod(output.fileno(), stat.S_IMODE(before[-1]))
            if display.resolve() != target or state(target) != before:
                raise RuntimeError(f"Settings changed during activation: {display}")
            try:
                candidate.replace(target)
            except OSError as error:
                if error.errno != errno.EBUSY:
                    raise
                # Bind-mounted files cannot be replaced with rename(2)
                target.write_text(result)
        finally:
            candidate.unlink(missing_ok=True)


if __name__ == "__main__":
    main(*sys.argv[1:])
