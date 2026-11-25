#!/bin/sh
# Block commit messages that add agent attribution trailers.
# Reads the agent hook payload from stdin: {"tool_input":{"command":"..."}}

cmd=$(jq -r '.tool_input.command // ""')

case "$cmd" in
  *git*commit*) ;;
  *) exit 0 ;;
esac

if printf '%s' "$cmd" | grep -qiE 'Co-Authored-By|Claude-Session'; then
  echo "Blocked: never add Co-Authored-By or Claude-Session trailers to commit messages. Recreate the commit without them." >&2
  exit 2
fi
