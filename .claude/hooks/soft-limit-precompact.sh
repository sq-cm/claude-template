#!/usr/bin/env bash
# soft-limit-precompact.sh — PreCompact hook (matcher: auto). Plan 230 § 229 ruling.
# Blocks proactive auto-compaction once the main session's context sits in the
# soft-limit band, so nothing is cut off mid-task; soft-limit-inject.sh then
# tells the session to hand off. Context size = the last real assistant
# message's usage (input + cache creation + cache read) in the transcript.
#   In band [SOFT_LIMIT_BLOCK_MIN, SOFT_LIMIT_BLOCK_MAX] (defaults 180000 and
#   300000) → write Vault/Logs/.soft-limit/<session_id> and exit 2 (block).
#   Below the band (200k models compact there) or above it (the hard-wall
#   safeguard on 1M models) → exit 0 and compaction runs.
# `manual` is never blocked. Sub-agents (`agent_id` present), malformed input,
# an unreadable transcript or any other error → exit 0: never block by accident.
# Bash 3.2 / Git Bash safe. Cleared by soft-limit-clear.sh.

INPUT=$(cat 2>/dev/null) || exit 0
command -v jq >/dev/null 2>&1 || exit 0

printf '%s' "$INPUT" | jq -e 'type == "object" and (has("agent_id") | not)' >/dev/null 2>&1 || exit 0
field() { printf '%s' "$INPUT" | jq -r --arg k "$1" '.[$k] // "" | strings' 2>/dev/null | tr -d '\r'; }
TRIGGER=$(field trigger); SID=$(field session_id); TP=$(field transcript_path)

[ "$TRIGGER" = "auto" ] || exit 0
case "$SID" in ''|*[!A-Za-z0-9._-]*|.|..) exit 0 ;; esac
[ -n "$TP" ] || exit 0
if command -v cygpath >/dev/null 2>&1; then TP=$(cygpath -u "$TP" 2>/dev/null || echo "$TP"); fi
[ -r "$TP" ] || exit 0

int_or() { case "$1" in ''|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }
MIN=$(int_or "${SOFT_LIMIT_BLOCK_MIN:-}" 180000)
MAX=$(int_or "${SOFT_LIMIT_BLOCK_MAX:-}" 300000)

# Last 500 lines bound the cost; this fires before every request past the threshold.
# Synthetic messages (local refusals such as "Prompt is too long") carry zero usage: skip them.
USED=$(tail -n 500 "$TP" 2>/dev/null | jq -R 'fromjson? | select(.type == "assistant" and (.message.usage | type) == "object" and .message.model != "<synthetic>")
  | .message.usage | (.input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.cache_read_input_tokens // 0)' 2>/dev/null | tail -n 1 | tr -d '\r')
case "$USED" in ''|*[!0-9]*) exit 0 ;; esac

[ "$USED" -ge "$MIN" ] && [ "$USED" -le "$MAX" ] || exit 0

DIR="${CLAUDE_PROJECT_DIR:-.}"
if command -v cygpath >/dev/null 2>&1; then DIR=$(cygpath -u "$DIR" 2>/dev/null || echo "$DIR"); fi
FLAG_DIR="$DIR/Vault/Logs/.soft-limit"
mkdir -p "$FLAG_DIR" 2>/dev/null || exit 0
printf '%s %s\n' "$USED" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" > "$FLAG_DIR/$SID" 2>/dev/null || exit 0

echo "Soft limit: auto-compaction blocked at $USED tokens (band $MIN–$MAX). Hand off to a fresh session; /compact still works." >&2
exit 2
