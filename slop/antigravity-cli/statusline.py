import argparse
import io
import json
import math
import os
import re
import sys
from collections.abc import Mapping
from dataclasses import dataclass, field
from datetime import UTC, datetime
from enum import IntEnum
from pathlib import Path
from typing import Literal

from rich.console import Console
from rich.text import Text

ANSI_AND_BIDI_RE = re.compile(
    r"\x1b(?:\][^\x07\x1b]*(?:\x07|\x1b\\)?|"
    r"\[[0-?]*[ -/]*[@-~]|[@-Z\\-_])|\x9b[0-?]*[ -/]*[@-~]"
    r"|[\u061c\u200e\u200f\u202a-\u202e\u2066-\u2069]"
)
CONTROL_WHITESPACE_RE = re.compile(r"[\x00-\x1f\x7f-\x9f\s]+")
TRAILING_LEFT_RE = re.compile(r"(?i)(?:^|[\s_-])left$")
HEX_COLOR_RE = re.compile(r"^#[0-9a-fA-F]{6}$")

COST_KEYS = ("total_usd", "total_cost_usd", "total", "amount", "usd")
COUNT_FIELDS = (("task_count", "task"), ("artifact_count", "artifact"))


class Group(IntEnum):
    MODEL = 0
    WORKSPACE = 1
    USAGE = 2
    QUOTA = 3
    MODES = 4
    COUNTS = 5


type Priority = tuple[int | float, ...]
type ColorSystem = Literal["standard", "truecolor"]


@dataclass(frozen=True)
class Theme:
    color_system: ColorSystem = "standard"
    model: str = "bold magenta"
    effort: str = "magenta"
    project: str = "bright_blue"
    branch: str = "cyan"
    cost: str = "magenta"
    ok_bold: str = "bold green"
    ok: str = "green"
    warn: str = "yellow"
    crit: str = "bold red"
    mode_bold: str = "bold cyan"
    mode: str = "cyan"
    dim: str = "dim"
    separator: str = "dim"


ANSI_THEME = Theme()


def load_theme(palette_path: Path | None) -> Theme:
    if palette_path is None:
        return ANSI_THEME
    try:
        raw = json.loads(palette_path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, ValueError):
        return ANSI_THEME
    if not isinstance(raw, Mapping):
        return ANSI_THEME

    def color(key: str, fallback: str) -> str:
        value = raw.get(key)
        if isinstance(value, str) and HEX_COLOR_RE.fullmatch(value):
            return value
        return fallback

    accent = color("accent", "")
    effort = color("effort", accent)
    project = color("project", "")
    branch = color("branch", "")
    cost = color("cost", effort)
    ok = color("ok", "")
    warn = color("warn", "")
    crit = color("crit", "")
    mode = color("mode", branch)
    dim = color("dim", "")
    separator = color("separator", dim)
    if not all((accent, project, branch, ok, warn, crit, dim)):
        return ANSI_THEME
    return Theme(
        color_system="truecolor",
        model=f"bold {accent}",
        effort=effort,
        project=project,
        branch=branch,
        cost=cost,
        ok_bold=f"bold {ok}",
        ok=ok,
        warn=warn,
        crit=f"bold {crit}",
        mode_bold=f"bold {mode}",
        mode=mode,
        dim=dim,
        separator=separator,
    )


@dataclass
class Segment:
    group: Group
    text: Text | None


@dataclass(frozen=True)
class DropAction:
    priority: Priority
    segment_index: int
    replacement: Text | None = None


def sanitize_text(value: object) -> str:
    if not isinstance(value, str):
        return ""
    safe = value.encode("utf-8", "replace").decode("utf-8")
    stripped = ANSI_AND_BIDI_RE.sub("", safe)
    return CONTROL_WHITESPACE_RE.sub(" ", stripped).strip()


def first_text(*values: object) -> str:
    return next(
        (text for value in values if (text := sanitize_text(value))), ""
    )


def get_mapping(
    payload: Mapping[str, object], key: str
) -> Mapping[str, object]:
    value = payload.get(key)
    return value if isinstance(value, Mapping) else {}


def parse_finite_number(value: object) -> float | None:
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        return None
    try:
        number = float(value)
    except OverflowError:
        return None
    return number if math.isfinite(number) else None


def format_percentage(
    label: str,
    percent: float,
    critical_threshold: int,
    warning_threshold: int,
    suffix: str,
    theme: Theme,
) -> tuple[Text, tuple[int, float]]:
    clamped = max(0.0, min(100.0, percent))
    rounded = round(clamped)
    formatted = "<1%" if 0.0 < clamped < 1.0 else f"{rounded}%"
    if rounded <= critical_threshold:
        return Text(f"{label} {formatted}{suffix}", theme.crit), (2, -clamped)
    if rounded <= warning_threshold:
        return Text(f"{label} {formatted}{suffix}", theme.warn), (1, -clamped)
    suffix_parts = [(suffix, theme.dim)] if suffix else []
    text = Text.assemble(
        (f"{label} ", theme.dim), (formatted, theme.ok_bold), *suffix_parts
    )
    return text, (0, 0.0)


def parse_reset_seconds(
    entry: Mapping[str, object], now: datetime
) -> float | None:
    for raw in (entry.get("reset_time"), entry.get("resets_at")):
        try:
            if isinstance(raw, str):
                cleaned = sanitize_text(raw)
                if not any(char in cleaned for char in "-:T"):
                    continue
                reset_at = datetime.fromisoformat(cleaned)
                if reset_at.tzinfo is None:
                    reset_at = reset_at.replace(tzinfo=UTC)
            elif (epoch := parse_finite_number(raw)) is not None:
                epoch = epoch / 1e3 if epoch > 1e12 else epoch
                reset_at = datetime.fromtimestamp(epoch, UTC)
            else:
                continue
            seconds = (reset_at - now).total_seconds()
            if math.isfinite(seconds) and seconds > 0:
                return seconds
        except (ValueError, TypeError, OverflowError, OSError):
            pass
    fallback = parse_finite_number(entry.get("reset_in_seconds"))
    return fallback if fallback is not None and fallback > 0 else None


def format_reset_duration(entry: Mapping[str, object]) -> str:
    delta = parse_reset_seconds(entry, datetime.now(UTC))
    if not delta:
        return ""
    minutes = int(delta // 60)
    if minutes >= 1440:
        days, hours = divmod(minutes // 60, 24)
        return f" - {days}d{hours}h" if hours else f" - {days}d"
    if minutes >= 60:
        hours, remaining = divmod(minutes, 60)
        return f" - {hours}h{remaining}m" if remaining else f" - {hours}h"
    return f" - {minutes}m" if minutes >= 1 else " - <1m"


def extract_cost(payload: Mapping[str, object]) -> float | None:
    raw_cost = payload.get("cost")
    cost = parse_finite_number(raw_cost)
    if cost is None and isinstance(raw_cost, Mapping):
        cost = next(
            (
                parsed
                for key in COST_KEYS
                if (parsed := parse_finite_number(raw_cost.get(key)))
                is not None
            ),
            None,
        )
    return cost


@dataclass
class StatusLineBuilder:
    theme: Theme = ANSI_THEME
    segments: list[Segment] = field(default_factory=list)
    drops: list[DropAction] = field(default_factory=list)
    model_index: int | None = None

    def add(self, group: Group, text: Text, priority: Priority) -> int:
        index = len(self.segments)
        self.segments.append(Segment(group, text))
        self.drops.append(DropAction(priority, index))
        return index

    def add_model(self, payload: Mapping[str, object]) -> None:
        model = get_mapping(payload, "model")
        name = first_text(model.get("display_name"), model.get("id"))
        if not name:
            return
        self.model_index = self.add(
            Group.MODEL, Text(name, self.theme.model), (7, 0)
        )
        effort = sanitize_text(model.get("effort"))
        if effort:
            pattern = rf"(?<![A-Za-z0-9]){re.escape(effort)}(?![A-Za-z0-9])"
            if not re.search(pattern, name, re.IGNORECASE):
                self.add(Group.MODEL, Text(effort, self.theme.effort), (5, 0))

    def add_workspace(self, payload: Mapping[str, object]) -> None:
        workspace = get_mapping(payload, "workspace")
        project_dir = first_text(
            workspace.get("project_dir"),
            workspace.get("current_dir"),
            payload.get("cwd"),
        )
        if project_dir:
            project_name = sanitize_text(Path(project_dir).name) or project_dir
            self.add(
                Group.WORKSPACE,
                Text(project_name, self.theme.project),
                (4, 1),
            )
        branch = first_text(
            get_mapping(payload, "git").get("branch"),
            get_mapping(payload, "vcs").get("branch"),
            payload.get("worktree_name"),
            workspace.get("worktree_name"),
        )
        if branch:
            self.add(Group.WORKSPACE, Text(branch, self.theme.branch), (4, 0))

    def add_usage(self, payload: Mapping[str, object]) -> None:
        context = get_mapping(payload, "context_window")
        raw_size = context.get("context_window_size")
        if raw_size is None or (parse_finite_number(raw_size) or 0) > 0:
            remaining = parse_finite_number(
                context.get("remaining_percentage")
            )
            used = parse_finite_number(context.get("used_percentage"))
            if remaining is None and used is not None:
                remaining = 100.0 - used
            if remaining is not None:
                text, urgency = format_percentage(
                    "ctx", remaining, 15, 30, " left", self.theme
                )
                priority: Priority = (8, *urgency, 1) if urgency[0] else (6, 1)
                self.add(Group.USAGE, text, priority)
        cost = extract_cost(payload)
        if cost is not None and cost >= 0:
            self.add(
                Group.USAGE,
                Text(f"${cost or 0.0:.2f}", self.theme.cost),
                (6, 0),
            )

    def add_quotas(self, payload: Mapping[str, object]) -> None:
        quotas = sorted(
            get_mapping(payload, "quota").items(),
            key=lambda item: str(item[0]),
        )
        for index, (key, entry) in enumerate(quotas):
            if not isinstance(entry, Mapping) or entry.get("disabled") is True:
                continue
            raw_label = first_text(
                entry.get("display_name"), entry.get("label"), str(key)
            )
            if not raw_label:
                continue
            label = raw_label.removeprefix("gemini-") or raw_label
            suffix = "" if TRAILING_LEFT_RE.search(label) else " left"
            rendered = self._format_quota_entry(label, suffix, entry)
            if rendered is None:
                continue
            plain, urgency = rendered
            reset = format_reset_duration(entry)
            full = (
                Text.assemble(plain, (reset, self.theme.dim))
                if reset
                else plain
            )
            priority: Priority = (
                (8, *urgency, -index) if urgency[0] else (3, -index)
            )
            segment_index = self.add(Group.QUOTA, full, priority)
            if reset:
                self.drops.append(
                    DropAction(
                        (2, *urgency, -index), segment_index, replacement=plain
                    )
                )

    def _format_quota_entry(
        self,
        label: str,
        suffix: str,
        entry: Mapping[str, object],
    ) -> tuple[Text, tuple[int, float]] | None:
        fraction = parse_finite_number(entry.get("remaining_fraction"))
        if fraction is not None:
            return format_percentage(
                label, fraction * 100.0, 10, 25, suffix, self.theme
            )
        raw_amount = entry.get("remaining_amount")
        amount = parse_finite_number(raw_amount)
        if amount is None or amount < 0:
            return None
        if amount == 0:
            return Text(f"{label} 0{suffix}", self.theme.crit), (2, 0.0)
        formatted = (
            str(raw_amount) if type(raw_amount) is int else f"{amount:g}"
        )
        suffix_parts = [(suffix, self.theme.dim)] if suffix else []
        text = Text.assemble(
            (f"{label} ", self.theme.dim),
            (formatted, self.theme.ok),
            *suffix_parts,
        )
        return text, (0, 0.0)

    def add_modes(self, payload: Mapping[str, object]) -> None:
        mode_index = 0
        vim_mode = sanitize_text(get_mapping(payload, "vim").get("mode"))
        if vim_mode and vim_mode.upper() != "NORMAL":
            self.add(
                Group.MODES,
                Text(f"[{vim_mode.lower()}]", self.theme.mode_bold),
                (1, -mode_index),
            )
            mode_index += 1
        cycle_mode = sanitize_text(payload.get("cycle_mode"))
        if cycle_mode:
            self.add(
                Group.MODES,
                Text(cycle_mode, self.theme.mode),
                (1, -mode_index),
            )
            mode_index += 1
        sandbox_enabled = get_mapping(payload, "sandbox").get("enabled")
        if isinstance(sandbox_enabled, bool):
            label, style = (
                ("sandbox", self.theme.ok)
                if sandbox_enabled
                else ("unsandboxed", self.theme.dim)
            )
            self.add(Group.MODES, Text(label, style), (1, -mode_index))

    def add_counts(self, payload: Mapping[str, object]) -> None:
        count_index = 0
        subagents = payload.get("subagents")
        if isinstance(subagents, list):
            running = sum(
                isinstance(item, Mapping) and item.get("status") == "running"
                for item in subagents
            )
            if running > 0:
                plural = "s" if running > 1 else ""
                self.add(
                    Group.COUNTS,
                    Text(f"{running} subagent{plural}", self.theme.warn),
                    (0, -count_index),
                )
                count_index += 1
        for field_name, singular in COUNT_FIELDS:
            count = payload.get(field_name)
            if type(count) is int and count > 0:
                plural = "s" if count > 1 else ""
                self.add(
                    Group.COUNTS,
                    Text(f"{count} {singular}{plural}", self.theme.dim),
                    (0, -count_index),
                )
                count_index += 1

    def render(self, skip_index: int | None = None) -> Text:
        groups: list[Text] = []
        for group in Group:
            parts = [
                segment.text
                for index, segment in enumerate(self.segments)
                if segment.group == group
                and segment.text is not None
                and index != skip_index
            ]
            if parts:
                groups.append(Text(" · ", self.theme.separator).join(parts))
        return Text(" | ", self.theme.separator).join(groups)

    def fit_width(self, max_width: int | None) -> Text:
        line = self.render()
        if max_width is None or line.cell_len <= max_width:
            return line
        for action in sorted(self.drops, key=lambda drop: drop.priority):
            if line.cell_len <= max_width:
                break
            remaining_count = sum(
                segment.text is not None for segment in self.segments
            )
            if action.replacement is None and remaining_count <= 1:
                break
            if (
                action.segment_index == self.model_index
                and action.replacement is None
            ):
                rest = self.render(skip_index=self.model_index)
                available = max_width - 3 - rest.cell_len
                if rest and available >= 2:
                    model_text = self.segments[action.segment_index].text
                    if model_text is not None:
                        shortened = model_text.copy()
                        shortened.truncate(available, overflow="ellipsis")
                        self.segments[action.segment_index].text = shortened
                        return self.render()
            self.segments[action.segment_index].text = action.replacement
            line = self.render()
        if line.cell_len > max_width:
            line.truncate(max_width, overflow="ellipsis")
        return line


def build_line(
    payload: Mapping[str, object], theme: Theme = ANSI_THEME
) -> Text:
    builder = StatusLineBuilder(theme=theme)
    builder.add_model(payload)
    builder.add_workspace(payload)
    builder.add_usage(payload)
    builder.add_quotas(payload)
    builder.add_modes(payload)
    builder.add_counts(payload)
    raw_width = parse_finite_number(payload.get("terminal_width"))
    max_width = (
        int(raw_width) if raw_width is not None and raw_width >= 1 else None
    )
    return builder.fit_width(max_width)


def no_color_enabled() -> bool:
    return bool(os.environ.get("NO_COLOR")) or (
        os.environ.get("CLICOLOR") == "0"
        and os.environ.get("CLICOLOR_FORCE", "") in ("", "0")
    )


def main() -> None:
    if isinstance(sys.stdout, io.TextIOWrapper):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    parser = argparse.ArgumentParser(add_help=False)
    parser.add_argument("--palette", type=Path, default=None)
    options, _ = parser.parse_known_args()
    theme = load_theme(options.palette)
    try:
        raw = sys.stdin.buffer.read().decode("utf-8").strip()
        payload = json.loads(raw) if raw else None
    except (OSError, UnicodeDecodeError, ValueError, RecursionError):
        return
    if not isinstance(payload, dict):
        return
    line = build_line(payload, theme)
    if not line.plain:
        return
    no_color = no_color_enabled()
    Console(
        color_system=None if no_color else theme.color_system,
        force_terminal=not no_color,
        no_color=no_color,
        highlight=False,
        markup=False,
        emoji=False,
        soft_wrap=True,
    ).print(line)


if __name__ == "__main__":
    main()
