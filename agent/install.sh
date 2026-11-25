#!/bin/bash
# Install the shared agent guardrails into Claude Code, Codex, and OpenCode.
# Safe to re-run: existing files are backed up, and the hook merges are
# idempotent.

set -euo pipefail

AGENT="$(cd "$(dirname "$0")" && pwd)"

link() {
  if [ -e "$2" ] && [ ! -L "$2" ]; then
    mv "$2" "$2.bak.$(date +%s)"
  fi
  ln -sfn "$1" "$2"
}

# Herdr owns its own per-agent integrations; let it install or update those
# before our hook merge so its SessionStart entries are preserved.
if command -v herdr >/dev/null 2>&1; then
  for target in claude codex opencode; do
    herdr integration install "$target" >/dev/null 2>&1 || echo "warning: herdr integration for $target did not install" >&2
  done
fi

mkdir -p "$HOME/.claude/hooks" "$HOME/.codex/hooks" "$HOME/.config/opencode/plugins"

# One set of global rules for every agent.
link "$AGENT/AGENTS.md" "$HOME/.claude/CLAUDE.md"
link "$AGENT/AGENTS.md" "$HOME/.codex/AGENTS.md"
link "$AGENT/AGENTS.md" "$HOME/.config/opencode/AGENTS.md"

# Claude and Codex use the same command hooks, just from different folders.
link "$AGENT/hooks/protect-env.sh" "$HOME/.claude/hooks/protect-env.sh"
link "$AGENT/hooks/block-attribution.sh" "$HOME/.claude/hooks/block-attribution.sh"
link "$AGENT/hooks/protect-env.sh" "$HOME/.codex/hooks/protect-env.sh"
link "$AGENT/hooks/block-attribution.sh" "$HOME/.codex/hooks/block-attribution.sh"

# OpenCode uses a plugin with the same hook scripts underneath.
link "$AGENT/opencode/guard.ts" "$HOME/.config/opencode/plugins/my-skills-guard.ts"
link "$AGENT/opencode/opencode.jsonc" "$HOME/.config/opencode/opencode.jsonc"

if [ -f "$HOME/.claude/settings.json" ]; then
  python3 "$AGENT/claude/merge-settings.py" "$HOME/.claude/settings.json"
else
  echo "warning: no ~/.claude/settings.json, skipped Claude hook merge" >&2
fi

python3 "$AGENT/codex/merge-hooks.py" "$HOME/.codex/hooks.json"

if [ ! -f "$HOME/.codex/config.toml" ]; then
  printf '[features]\nhooks = true\n' >"$HOME/.codex/config.toml"
elif ! grep -qE '^[[:space:]]*hooks[[:space:]]*=[[:space:]]*true' "$HOME/.codex/config.toml"; then
  echo "warning: set [features] hooks = true in ~/.codex/config.toml" >&2
fi

echo "agent guardrails installed for Claude Code, Codex, and OpenCode"
echo "Codex: run /hooks once to trust the new hooks; restart Claude to reload settings."
