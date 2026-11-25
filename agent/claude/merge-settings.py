#!/usr/bin/env python3
"""Merge the shared PreToolUse guardrails into a Claude settings.json.

Keeps every unrelated hook, including Herdr's SessionStart entry. Re-running is
idempotent: the old copies of these two guardrails are removed first.
"""

from __future__ import annotations

import json
import os
import shutil
import sys
import time

BLOCK = 'sh "$HOME/.claude/hooks/block-attribution.sh"'
PROTECT = 'sh "$HOME/.claude/hooks/protect-env.sh"'


def main() -> int:
    path = os.path.expanduser(
        sys.argv[1] if len(sys.argv) > 1 else "~/.claude/settings.json"
    )
    with open(path, encoding="utf-8") as handle:
        settings = json.load(handle)

    hooks = settings.setdefault("hooks", {})
    pre = hooks.setdefault("PreToolUse", [])

    kept = []
    for group in pre:
        if group.get("matcher") != "Bash":
            kept.append(group)
            continue

        handlers = []
        for handler in group.get("hooks", []):
            command = str(handler.get("command", ""))
            if "protect-env.sh" in command or "Co-Authored-By" in command:
                continue
            handlers.append(handler)
        if handlers:
            kept.append({**group, "hooks": handlers})

    kept.append(
        {
            "matcher": "Bash",
            "hooks": [
                {"type": "command", "command": BLOCK},
                {"type": "command", "command": PROTECT},
            ],
        }
    )
    hooks["PreToolUse"] = kept

    shutil.copy2(path, f"{path}.bak.{int(time.time())}")
    with open(path, "w", encoding="utf-8") as handle:
        json.dump(settings, handle, indent=2)
        handle.write("\n")

    print(f"updated {path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
