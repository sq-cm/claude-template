#!/usr/bin/env bash
# Bash 3.2 / Git Bash safe: no arrays, no `timeout`, POSIX+BSD/GNU portable.

set -u

DIR="${CLAUDE_PROJECT_DIR:-.}"
if command -v cygpath >/dev/null 2>&1; then
  DIR=$(cygpath -u "$DIR" 2>/dev/null || echo "$DIR")
fi

command -v jq >/dev/null 2>&1 || exit 0

redact() {
  # Case-insensitive keyword class spelled out character by character. BSD sed
  # has no `I` flag on s///, so this is the portable way to catch `api_key=`,
  # `Api_Key:` and `API_KEY=` without a case flag.
  KW='([Aa][Pp][Ii][-_]?[Kk][Ee][Yy]|[Tt][Oo][Kk][Ee][Nn]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?|[Pp][Aa][Ss][Ss][Pp][Hh][Rr][Aa][Ss][Ee]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][-_]?[Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][-_]?[Kk][Ee][Yy]|[Aa][Uu][Tt][Hh][-_]?[Kk][Ee][Yy])'

  # Armoured PGP private keys end their marker lines in `KEY BLOCK`.
  awk '
    /-----BEGIN [A-Z ]*PRIVATE KEY( BLOCK)?-----/ { print "***REDACTED PRIVATE KEY BLOCK***"; inkey=1; next }
    /-----END [A-Z ]*PRIVATE KEY( BLOCK)?-----/   { inkey=0; next }
    inkey != 1 { print }
  ' 2>/dev/null |
  # Second pass (sed): single-line token shapes. `-E`, never `-r` — `-r` is
  # GNU-only and this repo targets BSD sed (macOS) as well.
  sed -E \
    -e 's/sk-ant-[A-Za-z0-9_-]{16,}/sk-ant-***REDACTED***/g' \
    -e 's/(^|[^A-Za-z0-9_-])sk-(proj|svcacct|admin)-[A-Za-z0-9_-]{20,}/\1sk-***REDACTED***/g' \
    -e 's/sk-[A-Za-z0-9]{20,}/sk-***REDACTED***/g' \
    -e 's/gh[pousr]_[A-Za-z0-9]{16,}/gh_***REDACTED***/g' \
    -e 's/github_pat_[A-Za-z0-9_]{16,}/github_pat_***REDACTED***/g' \
    -e 's/AKIA[0-9A-Z]{16}/AKIA***REDACTED***/g' \
    -e 's/AIza[0-9A-Za-z_-]{35}/AIza***REDACTED***/g' \
    -e 's/GOCSPX-[A-Za-z0-9_-]{20,}/GOCSPX-***REDACTED***/g' \
    -e 's/([sr]k_live_)[A-Za-z0-9]{16,}/\1***REDACTED***/g' \
    -e 's/xox[abprs]-[A-Za-z0-9-]{10,}/xox-***REDACTED***/g' \
    -e 's#1//[A-Za-z0-9_-]{20,}#1//***REDACTED***#g' \
    -e 's/eyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}/***REDACTED JWT***/g' \
    -e 's/([Bb]earer )[A-Za-z0-9._-]{20,}/\1***REDACTED***/g' \
    -e "s/(([A-Za-z_]*)${KW}[A-Za-z_]*[\"']?[[:space:]]*[=:]>?[[:space:]]*)(\"[^[:space:]\"']{8,}\"|'[^[:space:]\"']{8,}'|(\")[^[:space:]\"']{8,}'?|(')[^[:space:]\"']{8,}\"?|[^[:space:]\"']{8,})/\\1\\5\\6***REDACTED***/g" \
    -e "s/(([A-Za-z_]*)${KW}[A-Za-z_]*[\"']?[[:space:]]*[=:]>?[[:space:]]*)(\"([^\"\\\\]|\\\\.){8,}(\"|\\\\?\$)|'([^'\\\\]|\\\\.){8,}('|\\\\?\$)|(\\*\\*\\*REDACTED\\*\\*\\*)?[^[:space:]\"'*][^[:space:]\"']{7,})/\\1***REDACTED***/g" \
    -e 's/glpat-[A-Za-z0-9_-]{20,}/glpat-***REDACTED***/g' \
    -e 's/(^|[^A-Za-z0-9_])(hf|npm)_[A-Za-z0-9]{30,}/\1\2_***REDACTED***/g' \
    -e 's/sk-or-v1-[A-Za-z0-9]{32,}/sk-or-v1-***REDACTED***/g' \
    -e 's/(^|[^A-Za-z0-9_])ntn_[A-Za-z0-9]{40,}/\1ntn_***REDACTED***/g' \
    -e 's/(^|[^A-Za-z0-9_])secret_[A-Za-z0-9]{40,}/\1secret_***REDACTED***/g' \
    -e 's/(^|[^A-Za-z0-9_])pk_[0-9]{4,}_[A-Za-z0-9]{20,}/\1pk_***REDACTED***/g' \
    -e 's/(^|[^A-Za-z0-9_])figd_[A-Za-z0-9_-]{30,}/\1figd_***REDACTED***/g' \
    -e 's#(hooks\.slack\.com/services/)[A-Za-z0-9/_-]+#\1***REDACTED***#g' \
    -e 's#(AccountKey=)[A-Za-z0-9+/=]{20,}#\1***REDACTED***#g' \
    -e 's#([A-Za-z][A-Za-z0-9+.-]*://[^/[:space:]:@]*:)[^@/[:space:]]+@#\1***REDACTED***@#g' \
    -e "s#([Aa]uthorization[\"']?[[:space:]]*[:=]?[[:space:]]*[\"']?[Bb]asic[[:space:]]+)[A-Za-z0-9+/=]{8,}#\\1***REDACTED***#g" \
    -e "s/((^|[[:space:]])(-u|--user)[[:space:]]+[\"']?[^[:space:]:\"']+:)[^[:space:]\"']+/\\1***REDACTED***/g" \
    -e "s/([[:space:]=:\"'])(\\*\\*\\*REDACTED\\*\\*\\*).*/\\1***REDACTED***/" \
    -e "s,(https?://([A-Za-z0-9.-]+|\\[[0-9A-Fa-f:.]+\\]):[0-9]+/[?]key=)[^][:space:]&#\"'<>)]+,\\1***REDACTED***,g" \
    2>/dev/null
}

INPUT="$(cat)"

SESSION_ID=$(printf '%s' "$INPUT" | jq -r '.session_id // empty' 2>/dev/null)
TRANSCRIPT=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty' 2>/dev/null)
TURN_NUM=$(printf '%s' "$INPUT" | jq -r '.turn_number // empty' 2>/dev/null)
LAST_ASSISTANT=$(printf '%s' "$INPUT" | jq -r '.last_assistant_message // empty' 2>/dev/null)

[ -n "$SESSION_ID" ] || exit 0
[ -n "$TRANSCRIPT" ] || exit 0
[ -f "$TRANSCRIPT" ] || exit 0

YEAR=$(date -u +%Y)
DATE=$(date -u +%Y-%m-%d)
CAP_ROOT="$DIR/Vault/Logs/Sessions/Captures"
OUT_DIR="$CAP_ROOT/$YEAR"

OUT_FILE=""
for existing in "$CAP_ROOT"/*/*"${SESSION_ID}".md; do
  [ -f "$existing" ] || continue
  OUT_FILE="$existing"
  break
done
NEW_SESSION_FILE=false
if [ -z "$OUT_FILE" ]; then
  mkdir -p "$OUT_DIR" 2>/dev/null || exit 0
  OUT_FILE="$OUT_DIR/${DATE}-${SESSION_ID}.md"
  NEW_SESSION_FILE=true
fi

CAP_TAIL_LINES=2000
RECENT=$(mktemp "${TMPDIR:-/tmp}/capture-recent.XXXXXX" 2>/dev/null) || exit 0
trap 'rm -f "$RECENT" 2>/dev/null' EXIT
tail -n "$CAP_TAIL_LINES" "$TRANSCRIPT" > "$RECENT" 2>/dev/null || exit 0

KEY="$TURN_NUM"
last_assistant_uuid() {
  jq -r 'select(.type == "assistant") | .uuid // empty' "$1" 2>/dev/null | tail -n 1
}
if [ -z "$KEY" ]; then
  KEY=$(last_assistant_uuid "$RECENT")
  [ -n "$KEY" ] || KEY=$(last_assistant_uuid "$TRANSCRIPT")
fi
[ -n "$KEY" ] || exit 0

# Already captured this turn — skip (handles double-Stop fires; does NOT
# collide with legitimately repeated identical text, since the key is the
# turn, not the text).
if [ -f "$OUT_FILE" ] && grep -qF "<!-- capture: turn=${KEY} " "$OUT_FILE" 2>/dev/null; then
  exit 0
fi

# jq -c, not -r: each candidate prompt is emitted as ONE JSON-encoded line, so
# tail -n 1 picks the last whole prompt. isMeta entries are text Claude Code
# injected as a "user" message — a skill body, a sub-agent report — not
# something the human typed. isCompactSummary entries are the auto-compaction
# summary Claude Code injects as a "user" message, not human text.
# The transcript entry format is internal and undocumented; these fields are
# observed on Claude Code 2.1.346.
last_user_text() {
  jq -c '
    select(.type == "user") |
    select(.isSidechain != true) |
    select(.isMeta != true) |
    select(.isCompactSummary != true) |
    select(
      (.message.content | type) == "string"
      or (
        (.message.content | type) == "array"
        and ([.message.content[] | select(.type == "tool_result")] | length) == 0
      )
    ) |
    select(has("tool_use_id") | not) |
    (
      if (.message.content | type) == "string" then .message.content
      else (.message.content | map(select(.type == "text") | .text) | join("\n"))
      end
    )
  ' "$1" 2>/dev/null | tail -n 1 | jq -r '.' 2>/dev/null
}
USER_TEXT=$(last_user_text "$RECENT")
[ -n "$USER_TEXT" ] || USER_TEXT=$(last_user_text "$TRANSCRIPT")

if [ -z "$USER_TEXT" ]; then
  USER_TEXT="(no human turn found)"
fi

ASSISTANT_TEXT="$LAST_ASSISTANT"
last_assistant_text() {
  jq -c '
    select(.type == "assistant") |
    select(.isSidechain != true) |
    (
      if (.message.content | type) == "string" then .message.content
      else (.message.content | map(select(.type == "text") | .text) | join("\n"))
      end
    )
  ' "$1" 2>/dev/null | tail -n 1 | jq -r '.' 2>/dev/null
}
if [ -z "$ASSISTANT_TEXT" ]; then
  ASSISTANT_TEXT=$(last_assistant_text "$RECENT")
  [ -n "$ASSISTANT_TEXT" ] || ASSISTANT_TEXT=$(last_assistant_text "$TRANSCRIPT")
fi
[ -n "$ASSISTANT_TEXT" ] || ASSISTANT_TEXT="(no assistant turn found)"

TS=$(date -u +%Y-%m-%dT%H:%M:%SZ)

CAP_MAX_BYTES=1048576
if [ -f "$OUT_FILE" ]; then
  # wc -c, not stat — stat's flags differ between BSD and GNU.
  CUR_BYTES=$(wc -c < "$OUT_FILE" 2>/dev/null | tr -d '[:space:]')
  case "$CUR_BYTES" in ''|*[!0-9]*) CUR_BYTES=0 ;; esac
  if [ "$CUR_BYTES" -gt "$CAP_MAX_BYTES" ]; then
    n=1
    while [ -f "${OUT_FILE%.md}.part${n}.md" ]; do n=$((n + 1)); done
    mv "$OUT_FILE" "${OUT_FILE%.md}.part${n}.md" 2>/dev/null || true
  fi
fi

if [ ! -f "$OUT_FILE" ]; then
  printf '# Session %s — captured turns\n\n' "$SESSION_ID" > "$OUT_FILE" 2>/dev/null || exit 0
fi

USER_TEXT_SAFE=$(printf '%s' "$USER_TEXT" | redact)
[ -n "$USER_TEXT_SAFE" ] || USER_TEXT_SAFE="(capture suppressed — redaction pass produced no output)"
ASSISTANT_TEXT_SAFE=$(printf '%s' "$ASSISTANT_TEXT" | redact)
[ -n "$ASSISTANT_TEXT_SAFE" ] || ASSISTANT_TEXT_SAFE="(capture suppressed — redaction pass produced no output)"

TMP_BLOCK=$(mktemp "${TMPDIR:-/tmp}/capture-log.XXXXXX" 2>/dev/null) || exit 0

{
  printf '<!-- capture: turn=%s ts=%s session=%s -->\n' "$KEY" "$TS" "$SESSION_ID"
  printf '## Turn %s — %s\n' "$KEY" "$TS"
  printf '**User:**\n'
  printf '%s\n' "$USER_TEXT_SAFE"
  printf '\n**Assistant:**\n'
  printf '%s\n' "$ASSISTANT_TEXT_SAFE"
  printf '\n---\n\n'
} > "$TMP_BLOCK" 2>/dev/null

cat "$TMP_BLOCK" >> "$OUT_FILE" 2>/dev/null
rm -f "$TMP_BLOCK" 2>/dev/null

CAP_RETAIN_DAYS=90
if [ "$NEW_SESSION_FILE" = "true" ] && [ -d "$CAP_ROOT" ] && command -v find >/dev/null 2>&1; then
  find "$CAP_ROOT" -type f -name '*.md' -mtime "+${CAP_RETAIN_DAYS}" -exec rm -f {} + 2>/dev/null || true
fi

exit 0
