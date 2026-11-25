#!/usr/bin/env python3
"""Merge the shared PreToolUse guardrails into a Codex hooks.json.

Keeps every unrelated hook, including Herdr's SessionStart entry. Re-running is
idempotent: the old copies of these two guardrails are removed first.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
import time

BLOCK = 'sh "$HOME/.codex/hooks/block-attribution.sh"'
PROTECT = 'sh "$HOME/.codex/hooks/protect-env.sh"'


def main() -> int:
    path = os.path.expanduser(
        sys.argv[1] if len(sys.argv) > 1 else "~/.codex/hooks.json"
    )
    if os.path.exists(path):
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
    else:
        data = {}

    hooks = data.setdefault("hooks", {})
    pre = hooks.setdefault("PreToolUse", [])

    kept = []
    for group in pre:
        if group.get("matcher") != "Bash":
            kept.append(group)
            continue

        handlers = []
        for handler in group.get("hooks", []):
            command = str(handler.get("command", ""))
            if "protect-env.sh" in command or "block-attribution.sh" in command:
                continue
            handlers.append(handler)
        if handlers:
            kept.append({**group, "hooks": handlers})

    kept.append(
        {
            "matcher": "Bash",
            "hooks": [
                {"type": "command", "command": BLOCK, "timeout": 10},
                {"type": "command", "command": PROTECT, "timeout": 10},
            ],
        }
    )
    hooks["PreToolUse"] = kept

    if os.path.exists(path):
        shutil.copy2(path, f"{path}.bak.{int(time.time())}")
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(data, handle, indent=2)
        handle.write("\n")

    print(f"updated {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
