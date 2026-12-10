#!/usr/bin/env bash
# load-orchestrator-rules.sh — prints root AGENTS.md (the Orchestrator's rules) into the main session (plan 228).
# Sub-agents load only CLAUDE.md -> Vault/Rules/all-agents.md; this hook is how the main session gets AGENTS.md.
# SessionStart re-fires on startup/resume/clear/compact, so the rules survive /compact. Unfenced and unmodified on purpose:
# the block is binding instruction, not reference data. Prints only if the file reads, is non-empty, contains
# "## Identity" and header+body is 10,000 bytes or fewer; otherwise prints one loud line telling the session to Read it.
# Must ALWAYS exit 0 — a failing SessionStart hook breaks session startup context loading.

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
