#!/usr/bin/env bash
# SessionStart re-fires on startup/resume/clear/compact/fork, so the rules survive /compact.
# Must ALWAYS exit 0 — only exit 0 is documented as success; any other code is
# a hook error (code.claude.com/docs/en/hooks.md).

set -u

DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
if command -v cygpath >/dev/null 2>&1; then
  DIR=$(cygpath -u "$DIR" 2>/dev/null || echo "$DIR")
fi

FILE="$DIR/AGENTS.md"
HEADER="=== Orchestrator rules (AGENTS.md) — binding instructions for the main session ==="
MAX_BYTES=10000

fail() {
  echo "AGENTS.md failed to load ($1) — Read AGENTS.md now before routing."
  exit 0
}

[ -f "$FILE" ] || fail "file not found"
BODY=$(cat "$FILE" 2>/dev/null) || fail "read error"
[ -n "$BODY" ] || fail "file empty"
case "$BODY" in
  *"## Identity"*) ;;
  *) fail "no ## Identity section" ;;
esac
SIZE=$(printf '%s\n%s\n' "$HEADER" "$BODY" | wc -c | tr -d ' ')
[ "$SIZE" -le "$MAX_BYTES" ] || fail "${SIZE} bytes, over ${MAX_BYTES}"

printf '%s\n%s\n' "$HEADER" "$BODY"
exit 0
