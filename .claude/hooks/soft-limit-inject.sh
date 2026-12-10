#!/usr/bin/env bash
# PostToolUse is the only route into an autonomous run.
# Sub-agents (`agent_id` present) → exit 0. Bash 3.2 / Git Bash safe.

INPUT=$(cat 2>/dev/null) || exit 0
command -v jq >/dev/null 2>&1 || exit 0

printf '%s' "$INPUT" | jq -e 'type == "object" and (has("agent_id") | not)' >/dev/null 2>&1 || exit 0
field() { printf '%s' "$INPUT" | jq -r --arg k "$1" '.[$k] // "" | strings' 2>/dev/null | tr -d '\r'; }
EVENT=$(field hook_event_name); SID=$(field session_id)
case "$SID" in ''|*[!A-Za-z0-9._-]*|.|..) exit 0 ;; esac

DIR="${CLAUDE_PROJECT_DIR:-.}"
if command -v cygpath >/dev/null 2>&1; then DIR=$(cygpath -u "$DIR" 2>/dev/null || echo "$DIR"); fi
FLAG="$DIR/Vault/Logs/.soft-limit/$SID"
REMIND_EVERY=10
[ -f "$FLAG" ] || exit 0

case "$EVENT" in
  UserPromptSubmit) ;;
  PostToolUse)
    N=$(cat "$FLAG.count" 2>/dev/null | tr -d '[:space:]')
    case "$N" in ''|*[!0-9]*) N=0 ;; esac
    N=$((N + 1))
    printf '%s\n' "$N" > "$FLAG.count" 2>/dev/null || exit 0
    [ $(( (N - 1) % REMIND_EVERY )) -eq 0 ] || exit 0
    ;;
  *) exit 0 ;;
esac

# read -d '' rather than $(cat <<'EOF'): Bash 3.2 mis-parses apostrophes in a heredoc inside $( ).
read -r -d '' MSG <<'EOF'
SOFT LIMIT (200k) REACHED. This overrides the general note that you don't need to wrap up early or hand off mid-task. Finish only the tool call or edit you are in the middle of and do not start the next sub-task. Then run /handoff-save as a soft-limit handoff: it starts the one fresh session itself, with no question and no card, so don't launch another. Then stop. If you are mid-way through something that can't pause safely, hand off now and say so in the handoff.
EOF

jq -cn --arg e "$EVENT" --arg m "$MSG" '{hookSpecificOutput: {hookEventName: $e, additionalContext: $m}}' 2>/dev/null
exit 0
