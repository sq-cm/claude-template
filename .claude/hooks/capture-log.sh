#!/usr/bin/env bash
# capture-log.sh — unattended, deterministic, per-turn raw capture of every
# Stop event (history: plans 187, 192, 193, 194 and 199 in CHANGELOG.md).
# Additive to, not a replacement for, the curated /log-session flow
# and the existing nudge Stop hook — writes verbatim, no model call, no
# summarisation. Never touches Vault/Memory/. Must ALWAYS exit 0.
#
# Bash 3.2 / Git Bash safe: no arrays, no `timeout`, POSIX+BSD/GNU portable.

set -u

DIR="${CLAUDE_PROJECT_DIR:-.}"
if command -v cygpath >/dev/null 2>&1; then
  DIR=$(cygpath -u "$DIR" 2>/dev/null || echo "$DIR")
fi

# Fail-safe: no jq, no capture. Better to capture nothing than corrupt a file.
command -v jq >/dev/null 2>&1 || exit 0

# Redact common secret shapes from captured turn text. Reads stdin, writes
# stdout. HEURISTIC, NOT EXHAUSTIVE — a novel token format will pass through.
# This is a harm-reduction pass on a cloud-synced plaintext log, not a
# guarantee; the primary control is still "do not paste secrets into a prompt".
# Fails CLOSED: the caller substitutes a placeholder if this produces nothing,
# because writing the raw text on a redactor failure defeats the whole point.
# After editing redact(), run: bash Vault/Scripts/tests/redact-regression.sh
redact() {
  # Case-insensitive keyword class spelled out character by character. BSD sed
  # has no `I` flag on s///, so this is the portable way to catch `api_key=`,
  # `Api_Key:` and `API_KEY=` without a case flag. `KW` feeds the two
  # key-value rules in the sed pass below.
  KW='([Aa][Pp][Ii][-_]?[Kk][Ee][Yy]|[Tt][Oo][Kk][Ee][Nn]|[Ss][Ee][Cc][Rr][Ee][Tt]|[Pp][Aa][Ss][Ss][Ww][Oo][Rr][Dd]|[Pp][Aa][Ss][Ss][Ww][Dd]|[Cc][Rr][Ee][Dd][Ee][Nn][Tt][Ii][Aa][Ll][Ss]?|[Pp][Aa][Ss][Ss][Pp][Hh][Rr][Aa][Ss][Ee]|[Pp][Rr][Ii][Vv][Aa][Tt][Ee][-_]?[Kk][Ee][Yy]|[Aa][Cc][Cc][Ee][Ss][Ss][-_]?[Kk][Ee][Yy]|[Aa][Uu][Tt][Hh][-_]?[Kk][Ee][Yy])'

  # First pass (awk): blank out the body of PEM-style key blocks, which span
  # lines and so cannot be matched by line-oriented sed. Armoured PGP private
  # keys end their marker lines in `KEY BLOCK` (plan 199).
  awk '
    /-----BEGIN [A-Z ]*PRIVATE KEY( BLOCK)?-----/ { print "***REDACTED PRIVATE KEY BLOCK***"; inkey=1; next }
    /-----END [A-Z ]*PRIVATE KEY( BLOCK)?-----/   { inkey=0; next }
    inkey != 1 { print }
  ' 2>/dev/null |
  # Second pass (sed): single-line token shapes. `-E`, never `-r` — `-r` is
  # GNU-only and this repo targets BSD sed (macOS) as well.
  # Plan 187 added OpenAI project/service-account/admin keys (left boundary so
  # kebab-case slugs are left alone), Google API keys, Google OAuth client
  # secrets and Stripe live keys; the specific sk- prefixes sit before the
  # generic sk- rule.
  # Plan 199 added GitLab `glpat-` tokens, Hugging Face and npm tokens, Slack
  # webhook paths, Azure AccountKey values, a password inside a URL
  # (scheme://user:pass@), Basic auth after an Authorization label, and
  # `-u user:pass`. Plan 223 added Notion (`ntn_`, legacy `secret_`),
  # OpenRouter, ClickUp and Figma tokens and hyphenated key labels; a bare
  # 64-hex rule was rejected because it would mask checksums. These twelve
  # rules run after the two key-value rules, so the older rules, the bearer
  # rule included, always see the original text first. The key-value rules
  # also accept `=>` as the separator. A placeholder that follows `:`, `=`, a
  # space or a quote triggers the last rule, so the rest of such a line is
  # hidden as well.
  # Three rules hide key=value secrets: the two key-value rules and the last
  # rule. The first key-value rule matches what the earlier single rule
  # matched and keeps an unclosed opening quote; the second extends a quoted
  # value to its closing quote or the end of the line, spaces and escaped
  # quotes included. Values under 8 characters pass through. The last rule
  # hides everything from the first placeholder that follows a space,
  # `=`, `:` or a quote to the end of the line. That closes the tested leaks
  # after a quoted label or a chained keyword. Harmless text after such a
  # secret goes too, bearer lines included, which is accepted.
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

# Reuse this session's existing file if one exists (a session's first-turn date is
# stable — don't re-derive the prefix each fire, or a session spanning midnight/year
# would split into two files). A plain for-loop rather than a nullglob array:
# an unmatched glob stays literal, the -f test rejects it, and nothing is
# dereferenced under set -u. Bash 3.2 / Git Bash safe: no arrays
# (matches Vault/Scripts/update.sh:8).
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

# Read the end of the transcript, not all of it. This hook runs every turn and
# the transcript grows all session, so three full jq scans per turn made the
# cost of a session quadratic (plan 187). The last assistant entry and the
# last human prompt are almost always within the final CAP_TAIL_LINES lines;
# each lookup below falls back to the full transcript when the tail yields
# nothing, so a very long tool-heavy turn is still captured correctly.
CAP_TAIL_LINES=2000
RECENT=$(mktemp "${TMPDIR:-/tmp}/capture-recent.XXXXXX" 2>/dev/null) || exit 0
trap 'rm -f "$RECENT" 2>/dev/null' EXIT
tail -n "$CAP_TAIL_LINES" "$TRANSCRIPT" > "$RECENT" 2>/dev/null || exit 0

# --- Idempotency key: turn_number, falling back to the last assistant
# transcript entry's uuid if turn_number is absent/empty.
KEY="$TURN_NUM"
last_assistant_uuid() {  # $1 = JSONL file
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

# --- Extract the last genuine human user turn from the transcript, scanning
# backward and skipping any "user" entry that is actually a tool_result.
# jq -c, not -r: each candidate prompt is emitted as ONE JSON-encoded line, so
# tail -n 1 picks the last whole prompt. With -r a multi-line prompt spanned
# several output lines and only its final line was kept (plan 187). isMeta
# entries are text Claude Code injected as a "user" message — a skill body, a
# sub-agent report — not something the human typed. isCompactSummary entries
# are the auto-compaction summary Claude Code injects as a "user" message, not
# human text (plan 187).
last_user_text() {  # $1 = JSONL file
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

# --- Assistant text: prefer last_assistant_message from stdin, else fall
# back to the last assistant text block in the transcript.
ASSISTANT_TEXT="$LAST_ASSISTANT"
last_assistant_text() {  # $1 = JSONL file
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

# Size bound: a single long session must not grow without limit. At 1 MB the
# current file is renamed to a .partN.md sibling and the next append starts a
# fresh file. The rename target deliberately does NOT end in
# "${SESSION_ID}.md", so the reuse glob above will not pick it up again.
# Placed here, after every early exit and after the duplicate-turn check: a
# rotation earlier would fire on turns that then exit without writing, and
# would leave the duplicate-turn grep reading the post-rotation empty file.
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

# Header on first write to a new session file.
if [ ! -f "$OUT_FILE" ]; then
  printf '# Session %s — captured turns\n\n' "$SESSION_ID" > "$OUT_FILE" 2>/dev/null || exit 0
fi

# Redact before writing. Fail closed: a placeholder beats a leaked secret.
# The guard is genuinely reachable — USER_TEXT already falls back to the
# literal "(no human turn found)" above, which survives redaction, so an empty
# result here means the pass failed rather than the turn being empty.
USER_TEXT_SAFE=$(printf '%s' "$USER_TEXT" | redact)
[ -n "$USER_TEXT_SAFE" ] || USER_TEXT_SAFE="(capture suppressed — redaction pass produced no output)"
ASSISTANT_TEXT_SAFE=$(printf '%s' "$ASSISTANT_TEXT" | redact)
[ -n "$ASSISTANT_TEXT_SAFE" ] || ASSISTANT_TEXT_SAFE="(capture suppressed — redaction pass produced no output)"

# Build the block in a temp file, then append atomically in one shot —
# avoids interleaving a partial block if the process is interrupted mid-write.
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

# Age bound: drop captures older than 90 days. Gated on NEW_SESSION_FILE and
# placed after the write, so it runs once per session rather than once per
# turn — gating alone is not enough, because a turn that exits early never
# creates the file and the next turn would set the flag again.
# -exec rm -f {} + rather than -delete, which is not portable across BSD and
# GNU find.
CAP_RETAIN_DAYS=90
if [ "$NEW_SESSION_FILE" = "true" ] && [ -d "$CAP_ROOT" ] && command -v find >/dev/null 2>&1; then
  find "$CAP_ROOT" -type f -name '*.md' -mtime "+${CAP_RETAIN_DAYS}" -exec rm -f {} + 2>/dev/null || true
fi

exit 0
