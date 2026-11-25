#!/bin/sh
# Block commands that would delete a .env file.
# Reads the agent hook payload from stdin: {"tool_input":{"command":"..."}}

cmd=$(jq -r '.tool_input.command // ""')

hits=$(printf '%s\n' "$cmd" | sed -E 's/(&&|\|\||[;|&])/\n/g' \
  | grep -E '(^|[^[:alnum:]_.-])(rm|unlink|shred|trash|trash-put)([[:space:]]|$)|[[:space:]]-delete([[:space:]]|$)' \
  | grep -oE '(^|[^[:alnum:]_.-])\.env(\.[[:alnum:]_-]+)*([^[:alnum:]_.-]|$)' \
  | sed -E 's/^[^.]//; s/[^[:alnum:]_-]$//' \
  | grep -vE '\.(example|sample|template|dist)$')
[ -z "$hits" ] && exit 0

echo "Blocked: this command would delete a .env file ($(echo $hits | tr ' ' ',')). The user's dev setup depends on it. Only stop the processes you started; never remove .env files. If a value must change, edit the file in place." >&2
exit 2
