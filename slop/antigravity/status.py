from datetime import datetime, timezone
import json
import math
import os
from pathlib import Path
import re
import sys

from rich.console import Console
from rich.text import Text

STRIP_RE = re.compile(
    r"\x1b(?:\][^\x07\x1b]*(?:\x07|\x1b\\)?|"
    r"\[[0-?]*[ -/]*[@-~]|[@-Z\\-_])|\x9b[0-?]*[ -/]*[@-~]"
    r"|[\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]"
)
WS_RE = re.compile(r"[\x00-\x1f\x7f-\x9f\s]+")
LEFT_RE = re.compile(r"(?i)(?:^|[\s_-])left$")


def clean(v: object) -> str:
    if not isinstance(v, str):
        return ""
    s = v.encode("utf-8", "replace").decode("utf-8")
    return WS_RE.sub(" ", STRIP_RE.sub("", s)).strip()


def num(v: object) -> float | None:
    if isinstance(v, bool) or not isinstance(v, (int, float)):
        return None
    try:
        n = float(v)
    except OverflowError:
        return None
    return n if math.isfinite(n) else None


def fmt_pct(
    lbl: str, val: float, red: int, yel: int, sfx: str
) -> tuple[Text, tuple[int, float]]:
    cl = max(0.0, min(100.0, val))
    pct = round(cl)
    s = "<1%" if 0.0 < cl < 1.0 else f"{pct}%"
    if pct <= red:
        return Text(f"{lbl} {s}{sfx}", "bold red"), (2, -cl)
    if pct <= yel:
        return Text(f"{lbl} {s}{sfx}", "yellow"), (1, -cl)
    t = [(sfx, "dim")] if sfx else []
    return (
        Text.assemble((f"{lbl} ", "dim"), (s, "bold green"), *t),
        (0, 0.0),
    )


def fmt_reset(e: dict) -> str:
    now, delta = datetime.now(timezone.utc), None
    for raw in (e.get("reset_time"), e.get("resets_at")):
        try:
            if isinstance(raw, str):
                s = clean(raw)
                if not any(c in s for c in "-:T"):
                    continue
                dt = datetime.fromisoformat(s)
                if dt.tzinfo is None:
                    dt = dt.replace(tzinfo=timezone.utc)
            elif (ep := num(raw)) is not None:
                ep = ep / 1e3 if ep > 1e12 else ep
                dt = datetime.fromtimestamp(ep, timezone.utc)
            else:
                continue
            if math.isfinite(s := (dt - now).total_seconds()):
                if s > 0:
                    delta = s
                    break
        except (ValueError, TypeError, OverflowError, OSError):
            pass
    if delta is None and (sec := num(e.get("reset_in_seconds"))):
        delta = sec if sec > 0 else None
    if not delta:
        return ""
    m = int(delta // 60)
    if m >= 1440:
        d, h = divmod(m // 60, 24)
        return f" - {d}d{h}h" if h else f" - {d}d"
    if m >= 60:
        h, r = divmod(m, 60)
        return f" - {h}h{r}m" if r else f" - {h}h"
    return f" - {m}m" if m >= 1 else " - <1m"


def build_line(p: dict) -> Text:
    items: list[list] = []
    drops: list[tuple[tuple, int, Text | None]] = []

    def add(grp: int, txt: Text, prio: tuple) -> int:
        items.append([grp, txt])
        drops.append((prio, len(items) - 1, None))
        return len(items) - 1

    def first(*vals: object) -> str:
        return next((s for v in vals if (s := clean(v))), "")

    def getd(k: str) -> dict:
        return v if isinstance(v := p.get(k), dict) else {}

    model = getd("model")
    name = first(model.get("display_name"), model.get("id"))
    m_idx = (
        add(0, Text(name, "bold magenta"), (7, 0)) if name else -1
    )
    if name and (eff := clean(model.get("effort"))):
        pat = rf"(?<![A-Za-z0-9]){re.escape(eff)}(?![A-Za-z0-9])"
        if not re.search(pat, name, re.I):
            add(0, Text(eff, "magenta"), (5, 0))

    ws = getd("workspace")
    pdir = first(
        ws.get("project_dir"), ws.get("current_dir"), p.get("cwd")
    )
    if pdir:
        proj = clean(Path(pdir).name) or pdir
        add(1, Text(proj, "bright_blue"), (4, 1))
    br = first(
        getd("git").get("branch"), getd("vcs").get("branch"),
        p.get("worktree_name"), ws.get("worktree_name"),
    )
    if br:
        add(1, Text(br, "cyan"), (4, 0))

    ctx = getd("context_window")
    raw_sz = ctx.get("context_window_size")
    if raw_sz is None or (num(raw_sz) or 0) > 0:
        rem = num(ctx.get("remaining_percentage"))
        u = num(ctx.get("used_percentage"))
        if rem is None and u is not None:
            rem = 100.0 - u
        if rem is not None:
            txt, urg = fmt_pct("ctx", rem, 15, 30, " left")
            add(2, txt, (8, *urg, 1) if urg[0] else (6, 1))
    c_raw = p.get("cost")
    cost = num(c_raw)
    if cost is None and isinstance(c_raw, dict):
        ks = ("total_usd", "total_cost_usd", "total", "amount", "usd")
        cost = next(
            (c for k in ks if (c := num(c_raw.get(k))) is not None),
            None,
        )
    if cost is not None and cost >= 0:
        add(2, Text("$" + f"{cost or 0.0:.2f}", "magenta"), (6, 0))

    for i, (k, e) in enumerate(
        sorted(getd("quota").items(), key=lambda x: str(x[0]))
    ):
        if not isinstance(e, dict) or e.get("disabled") is True:
            continue
        raw = first(e.get("display_name"), e.get("label"), str(k))
        if not raw:
            continue
        lbl = raw.removeprefix("gemini-") or raw
        sfx = "" if LEFT_RE.search(lbl) else " left"
        frac = num(e.get("remaining_fraction"))
        a_raw = e.get("remaining_amount")
        amt = num(a_raw)
        if frac is not None:
            plain, urg = fmt_pct(lbl, frac * 100.0, 10, 25, sfx)
        elif amt is not None and amt >= 0:
            if amt == 0:
                plain, urg = Text(f"{lbl} 0{sfx}", "bold red"), (2, 0.0)
            else:
                a_s = str(a_raw) if type(a_raw) is int else f"{amt:g}"
                t = [(sfx, "dim")] if sfx else []
                plain = Text.assemble(
                    (f"{lbl} ", "dim"), (a_s, "green"), *t
                )
                urg = (0, 0.0)
        else:
            continue
        rst = fmt_reset(e)
        full = Text.assemble(plain, (rst, "dim")) if rst else plain
        idx = add(3, full, (8, *urg, -i) if urg[0] else (3, -i))
        if rst:
            drops.append(((2, *urg, -i), idx, plain))

    m_i = 0
    if (vm := clean(getd("vim").get("mode"))) and vm.upper() != "NORMAL":
        add(4, Text(f"[{vm.lower()}]", "bold cyan"), (1, -m_i))
        m_i += 1
    if cm := clean(p.get("cycle_mode")):
        add(4, Text(cm, "cyan"), (1, -m_i))
        m_i += 1
    if isinstance(en := getd("sandbox").get("enabled"), bool):
        st = ("sandbox", "green") if en else ("unsandboxed", "dim")
        add(4, Text(*st), (1, -m_i))

    c_i = 0
    if isinstance(subs := p.get("subagents"), list):
        n = sum(
            isinstance(x, dict) and x.get("status") == "running"
            for x in subs
        )
        if n > 0:
            s = "s" if n > 1 else ""
            add(5, Text(f"{n} subagent{s}", "yellow"), (0, -c_i))
            c_i += 1
    for k, w in (("task_count", "task"), ("artifact_count", "artifact")):
        if type(n := p.get(k)) is int and n > 0:
            s = "s" if n > 1 else ""
            add(5, Text(f"{n} {w}{s}", "dim"), (0, -c_i))
            c_i += 1

    def join(skip: int = -1) -> Text:
        gs = [
            Text(" · ", "dim").join(ps)
            for g in range(6)
            if (
                ps := [
                    t
                    for i, (gr, t) in enumerate(items)
                    if gr == g and t is not None and i != skip
                ]
            )
        ]
        return Text(" | ", "dim").join(gs)

    line, tw = join(), num(p.get("terminal_width"))
    max_w = int(tw) if tw is not None and tw >= 1 else None
    if max_w is None or line.cell_len <= max_w:
        return line

    for _, idx, repl in sorted(drops, key=lambda d: d[0]):
        if line.cell_len <= max_w:
            break
        if repl is None and sum(t is not None for _, t in items) <= 1:
            break
        if idx == m_idx and repl is None:
            rest = join(skip=m_idx)
            if rest and (avail := max_w - 3 - rest.cell_len) >= 2:
                short = items[idx][1].copy()
                short.truncate(avail, overflow="ellipsis")
                items[idx][1] = short
                return join()
        items[idx][1] = repl
        line = join()
    if line.cell_len > max_w:
        line.truncate(max_w, overflow="ellipsis")
    return line


def main() -> None:
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    try:
        raw = sys.stdin.buffer.read().decode("utf-8").strip()
        payload = json.loads(raw) if raw else None
    except (OSError, UnicodeDecodeError, ValueError, RecursionError):
        return
    if not isinstance(payload, dict):
        return
    if not (line := build_line(payload)).plain:
        return
    nc = bool(os.environ.get("NO_COLOR")) or (
        os.environ.get("CLICOLOR") == "0"
        and os.environ.get("CLICOLOR_FORCE", "") in ("", "0")
    )
    Console(
        color_system=None if nc else "standard",
        force_terminal=not nc, no_color=nc, highlight=False,
        markup=False, emoji=False, soft_wrap=True,
    ).print(line)


if __name__ == "__main__":
    main()
