#!/usr/bin/env python3
"""Custom status line for Antigravity CLI (agy).

Reads the session state JSON piped to stdin by `agy` and prints a 3-line
ANSI-colored status bar modeled after Diego's Claude Code ccstatusline setup,
plus the active 5-hour quota window countdown and remaining percentage.

Configure in Antigravity CLI with:
    /statusline ~/.config/agy/statusline.py
"""

from __future__ import annotations

import json
import os
import subprocess
import sys
from datetime import datetime, timezone
from typing import Any

RESET = "\033[0m"
DIM = "\033[2m"
BRIGHT_RED = "\033[91m"
CYAN = "\033[36m"
YELLOW = "\033[33m"
GREEN = "\033[32m"
BLUE = "\033[34m"
MAGENTA = "\033[35m"

SEP = f"{DIM} | {RESET}"
THIRD_PARTY_HINTS = ("claude", "opus", "sonnet", "haiku", "gpt", "codex", "o1", "o3", "o4")


def colorize(text: str, color: str) -> str:
    return f"{color}{text}{RESET}"


def run_git(cwd: str, args: list[str]) -> str | None:
    try:
        res = subprocess.run(
            ["git", "-C", cwd, *args],
            capture_output=True,
            text=True,
            timeout=1.0,
            check=False,
        )
    except (OSError, subprocess.TimeoutExpired):
        return None
    if res.returncode != 0:
        return None
    return res.stdout


def get_git_info(cwd: str) -> tuple[str | None, int, int]:
    if not cwd or not os.path.isdir(cwd):
        return None, 0, 0

    branch = run_git(cwd, ["symbolic-ref", "--short", "HEAD"])
    if branch is None:
        branch = run_git(cwd, ["rev-parse", "--short", "HEAD"])
    if branch is None:
        return None, 0, 0

    branch = branch.strip()
    if not branch:
        return None, 0, 0

    added = 0
    deleted = 0
    for diff_args in (["diff", "--numstat"], ["diff", "--cached", "--numstat"]):
        out = run_git(cwd, diff_args)
        if not out:
            continue
        for line in out.splitlines():
            parts = line.split("\t", 2)
            if len(parts) < 2:
                continue
            ins, dels = parts[0], parts[1]
            if ins.isdigit():
                added += int(ins)
            if dels.isdigit():
                deleted += int(dels)

    return branch, added, deleted


def parse_reset_seconds(bucket: dict[str, Any]) -> int | None:
    secs = bucket.get("reset_in_seconds")
    if isinstance(secs, (int, float)) and not isinstance(secs, bool):
        return max(0, int(round(secs)))

    reset_time = bucket.get("reset_time")
    if isinstance(reset_time, str) and reset_time:
        try:
            dt = datetime.fromisoformat(reset_time.replace("Z", "+00:00"))
            if dt.tzinfo is None:
                dt = dt.replace(tzinfo=timezone.utc)
            delta = (dt - datetime.now(timezone.utc)).total_seconds()
            return max(0, int(round(delta)))
        except ValueError:
            return None
    return None


def pick_5h_bucket(quota: Any, model_name: str) -> dict[str, Any] | None:
    if not isinstance(quota, dict) or not quota:
        return None

    active: dict[str, dict[str, Any]] = {
        k: v
        for k, v in quota.items()
        if isinstance(k, str) and isinstance(v, dict) and not v.get("disabled")
    }
    if not active:
        return None

    lower_model = model_name.lower()
    is_3p = any(hint in lower_model for hint in THIRD_PARTY_HINTS)
    preferred_family = "3p" if is_3p else "gemini"
    preferred_key = f"{preferred_family}-5h"

    if preferred_key in active:
        return active[preferred_key]

    for key, bucket in active.items():
        lk = key.lower()
        if preferred_family in lk and ("5h" in lk or "five_hour" in lk or "5_hour" in lk):
            return bucket

    for key, bucket in active.items():
        lk = key.lower()
        if "5h" in lk or "five_hour" in lk or "5_hour" in lk:
            return bucket

    # Fallback: any non-weekly bucket resetting within ~5 hours (18300s = 5h + 5m grace)
    short_candidates: list[tuple[int, dict[str, Any]]] = []
    for key, bucket in active.items():
        lk = key.lower()
        if "week" in lk or "7d" in lk:
            continue
        secs = parse_reset_seconds(bucket)
        if secs is not None and secs <= 18300:
            priority = 0 if preferred_family in lk else 1
            short_candidates.append((priority, bucket))

    if short_candidates:
        short_candidates.sort(key=lambda item: item[0])
        return short_candidates[0][1]

    return None


def format_duration(secs: int) -> str:
    hours, rem = divmod(secs, 3600)
    mins = rem // 60
    if hours > 0:
        return f"{hours}h{mins:02d}m"
    if mins > 0:
        return f"{mins}m"
    if secs > 0:
        return "<1m"
    return "0m"


def format_5h_segment(quota: Any, model_name: str) -> str | None:
    bucket = pick_5h_bucket(quota, model_name)
    if bucket is None:
        return None

    secs = parse_reset_seconds(bucket)
    frac = bucket.get("remaining_fraction")
    pct: int | None = None
    if isinstance(frac, (int, float)) and not isinstance(frac, bool):
        pct = max(0, min(100, int(round(frac * 100))))

    if secs is None and pct is None:
        return None

    if secs is not None and pct is not None:
        label = f"5h: {format_duration(secs)} left ({pct}%)"
    elif secs is not None:
        label = f"5h: {format_duration(secs)} left"
    else:
        label = f"5h: {pct}%"

    if pct is not None and pct < 10:
        color = BRIGHT_RED
    elif pct is not None and pct < 30:
        color = YELLOW
    else:
        color = MAGENTA

    return colorize(label, color)


def format_model_name(model: Any) -> str:
    if not isinstance(model, dict):
        return "—"
    name = model.get("display_name") or model.get("id") or "—"
    effort = model.get("effort")
    if isinstance(effort, str) and effort and effort.lower() not in name.lower():
        name = f"{name} ({effort.capitalize()})"
    return name


def main() -> int:
    raw = sys.stdin.read()
    try:
        data = json.loads(raw) if raw.strip() else {}
    except json.JSONDecodeError:
        data = {}
    if not isinstance(data, dict):
        data = {}

    model_name = format_model_name(data.get("model"))
    workspace = data.get("workspace") if isinstance(data.get("workspace"), dict) else {}
    cwd = workspace.get("current_dir") or data.get("cwd") or ""

    # Line 1: Model | Git branch | Git changes
    line1_parts = [colorize(f"Model: {model_name}", BRIGHT_RED)]
    branch, added, deleted = get_git_info(cwd)
    if branch:
        line1_parts.append(colorize(f"⎇ {branch}", CYAN))
        line1_parts.append(colorize(f"(+{added},-{deleted})", YELLOW))

    # Line 2: Context used | 5h window
    ctx = data.get("context_window") if isinstance(data.get("context_window"), dict) else {}
    used_pct = ctx.get("used_percentage")
    if not isinstance(used_pct, (int, float)) or isinstance(used_pct, bool):
        used_pct = 0.0
    line2_parts = [colorize(f"Ctx Used: {used_pct:.1f}%", GREEN)]

    five_h = format_5h_segment(data.get("quota"), model_name)
    if five_h:
        line2_parts.append(five_h)

    lines = [SEP.join(line1_parts), SEP.join(line2_parts)]
    if cwd:
        lines.append(colorize(f"cwd: {cwd}", BLUE))

    sys.stdout.write("\n".join(lines) + "\n")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
