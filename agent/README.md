# agent

One set of agent guardrails and instructions, shared by every harness on this
machine. It is installed by `../install.sh`, or directly by `./install.sh`.

## What is shared

| Piece | Claude Code | Codex | OpenCode | Other agents |
| --- | --- | --- | --- | --- |
| Global rules | `~/.claude/CLAUDE.md` | `~/.codex/AGENTS.md` | `~/.config/opencode/AGENTS.md` | `AGENTS.md` / `GEMINI.md` |
| Protect `.env` | `PreToolUse` hook | `PreToolUse` hook | `my-skills-guard.ts` plugin | per-agent hook |
| No attribution trailers | `PreToolUse` hook | `PreToolUse` hook | `my-skills-guard.ts` plugin | per-agent hook |
| Session state in Herdr | Herdr integration | Herdr integration | Herdr integration | Herdr integration |
| Config | `~/.claude/settings.json` | `~/.codex/config.toml` + `hooks.json` | `~/.config/opencode/opencode.jsonc` | agent-specific |

The two guardrails are ordinary shell scripts in `hooks/`, so Claude and Codex
run the same code. OpenCode runs the same scripts from its plugin. Herdr owns
its own session-state hooks, so those are installed by `herdr integration
install`, not copied here.

## What is not portable

These are harness-specific and stay where they are:

- `model`, `effortLevel`, `env.CLAUDE_CODE_SUBAGENT_MODEL` - model choice differs
  per provider. Set each agent's own default.
- `theme` and `~/.claude/themes/` - Claude's theme format is not shared.
- `enabledPlugins` - Claude plugin state. The skills themselves are portable via
  `my-skills`.
- Herdr's hook bodies - Herdr generates and updates them per agent.

MCP servers would be portable in principle, but none are configured right now.
If you add some, keep the server definitions in one file and generate each
agent's native config from it.

## Install

```bash
~/Projects/system/hyprland-dots/agent/install.sh
```

It is idempotent. Existing real files are moved to `<path>.bak.<timestamp>`
before being replaced with symlinks. The two merge scripts preserve unrelated
hooks, including Herdr's `SessionStart` entry.

## Verify

```bash
# The scripts should block and allow these.
echo '{"tool_input":{"command":"rm .env"}}' | sh hooks/protect-env.sh; echo "exit=$?"
echo '{"tool_input":{"command":"rm notes.txt"}}' | sh hooks/protect-env.sh; echo "exit=$?"
echo '{"tool_input":{"command":"git commit -m \"x Co-Authored-By: y\""}}' | sh hooks/block-attribution.sh; echo "exit=$?"
echo '{"tool_input":{"command":"git commit -m \"plain\""}}' | sh hooks/block-attribution.sh; echo "exit=$?"

# Codex and Claude hook config
python3 -m json.tool ~/.codex/hooks.json >/dev/null && echo "codex hooks json ok"
python3 -m json.tool ~/.claude/settings.json >/dev/null && echo "claude settings json ok"
```

Codex asks you to trust new or changed hooks once. Run `/hooks` in Codex and
approve them; a changed hook needs approval again.

## Adding another agent

1. Find where it reads global instructions and link `AGENTS.md` there.
2. If it has a pre-shell hook, point it at `hooks/protect-env.sh` and
   `hooks/block-attribution.sh` with the command JSON on stdin.
3. If it has no pre-shell hook, use its permission or sandbox rules as the
   backstop, and rely on `AGENTS.md` for the rest.
