#!/usr/bin/env bash
# soft-limit-clear.sh — PostCompact, SessionStart (matcher: compact) and
# SessionEnd hook. Plan 230 § 229 ruling.
# Deletes this session's soft-limit flag and PostToolUse counter once the
# context has been compacted or the session ends. Never on `resume`: a resumed
# session still carries its full context, so the flag must survive.
# Sub-agents (`agent_id` present), malformed input or any error → exit 0.
# Always exits 0, never prints. Bash 3.2 / Git Bash safe.

INPUT=$(cat 2>/dev/null) || exit 0
command -v jq >/dev/null 2>&1 || exit 0

printf '%s' "$INPUT" | jq -e 'type == "object" and (has("agent_id") | not)' >/dev/null 2>&1 || exit 0
field() { printf '%s' "$INPUT" | jq -r --arg k "$1" '.[$k] // "" | strings' 2>/dev/null | tr -d '\r'; }
EVENT=$(field hook_event_name); SID=$(field session_id)
case "$SID" in ''|*[!A-Za-z0-9._-]*|.|..) exit 0 ;; esac
# Belt and braces beside the settings.json matcher: SessionStart clears only after a compaction.
[ "$EVENT" != "SessionStart" ] || [ "$(field source)" = "compact" ] || exit 0

DIR="${CLAUDE_PROJECT_DIR:-.}"
if command -v cygpath >/dev/null 2>&1; then DIR=$(cygpath -u "$DIR" 2>/dev/null || echo "$DIR"); fi
rm -f "$DIR/Vault/Logs/.soft-limit/$SID" "$DIR/Vault/Logs/.soft-limit/$SID.count" 2>/dev/null
exit 0
