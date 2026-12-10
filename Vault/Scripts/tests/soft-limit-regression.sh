#!/usr/bin/env bash

set -u

HOOKS="${SOFT_LIMIT_HOOKS:-.claude/hooks}"
for h in soft-limit-precompact.sh soft-limit-inject.sh soft-limit-clear.sh; do
  [ -f "$HOOKS/$h" ] || { echo "Cannot find $HOOKS/$h. Run this from the repo root."; exit 2; }
done
command -v jq >/dev/null 2>&1 || { echo "jq not found; the hooks need it."; exit 2; }
HOOKS="$(cd "$HOOKS" && pwd)"
PRE="$HOOKS/soft-limit-precompact.sh"; INJ="$HOOKS/soft-limit-inject.sh"; CLR="$HOOKS/soft-limit-clear.sh"

T=$(mktemp -d "${TMPDIR:-/tmp}/soft-limit-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

failures=0
OUT=""
CODE=0
SID="test-session-1"

ok()  { echo "pass  $1"; }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

expect() {
  if [ "$CODE" -ne "$2" ]; then bad "$1" "exit $CODE, expected $2"; return; fi
  case "$3" in
    empty)   [ -z "$OUT" ] || { bad "$1" "expected no output, got: $(printf '%s' "$OUT" | head -1)"; return; } ;;
    message) printf '%s' "$OUT" | jq -e '.hookSpecificOutput.additionalContext | startswith("SOFT LIMIT (200k) REACHED.")' >/dev/null 2>&1 \
               || { bad "$1" "no soft-limit additionalContext in: $(printf '%s' "$OUT" | head -1)"; return; } ;;
  esac
  ok "$1"
}

expect_file() {
  if [ "$3" = present ] && [ -f "$2" ]; then ok "$1"
  elif [ "$3" = absent ] && [ ! -f "$2" ]; then ok "$1"
  else bad "$1" "$(basename "$2") should be $3"; fi
}

newcase() { D="$T/$1"; mkdir -p "$D"; FLAG="$D/Vault/Logs/.soft-limit/$SID"; }

transcript() {
  TP="$D/transcript.jsonl"
  {
    echo '{"type":"user","message":{"role":"user","content":"hi"}}'
    echo '{"type":"assistant","message":{"model":"claude-test","usage":{"input_tokens":10,"cache_creation_input_tokens":0,"cache_read_input_tokens":0}}}'
    printf '{"type":"assistant","message":{"model":"claude-test","usage":{"input_tokens":5,"cache_creation_input_tokens":1000,"cache_read_input_tokens":%s}}}\n' $(( $1 - 1005 ))
    echo '{"type":"assistant","message":{"model":"<synthetic>","usage":{"input_tokens":0,"cache_creation_input_tokens":0,"cache_read_input_tokens":0}}}'
  } > "$TP"
}

run() { OUT=$(printf '%s' "$2" | CLAUDE_PROJECT_DIR="$D" bash "$1" 2>/dev/null); CODE=$?; }

pc() { printf '{"session_id":"%s","hook_event_name":"PreCompact","trigger":"%s","transcript_path":"%s","cwd":"%s"%s}' "$SID" "$1" "$TP" "$D" "${2:-}"; }
ev() { printf '{"session_id":"%s","hook_event_name":"%s"%s}' "$SID" "$1" "${2:-}"; }

newcase block; transcript 200000
run "$PRE" "$(pc auto)"
expect "precompact: auto in band blocks (exit 2)" 2 empty
expect_file "precompact: auto in band writes the flag" "$FLAG" present

newcase manual; transcript 200000
run "$PRE" "$(pc manual)"
expect "precompact: manual passes" 0 empty
expect_file "precompact: manual writes no flag" "$FLAG" absent

newcase below; transcript 179999
run "$PRE" "$(pc auto)"
expect "precompact: below SOFT_LIMIT_BLOCK_MIN passes" 0 empty
expect_file "precompact: below MIN writes no flag" "$FLAG" absent

newcase above; transcript 300001
run "$PRE" "$(pc auto)"
expect "precompact: above SOFT_LIMIT_BLOCK_MAX passes" 0 empty

newcase override; transcript 60000
OUT=$(pc auto | SOFT_LIMIT_BLOCK_MIN=50000 SOFT_LIMIT_BLOCK_MAX=90000 CLAUDE_PROJECT_DIR="$D" bash "$PRE" 2>/dev/null); CODE=$?
expect "precompact: env band 50k-90k blocks at 60k" 2 empty
transcript 95000
OUT=$(pc auto | SOFT_LIMIT_BLOCK_MIN=50000 SOFT_LIMIT_BLOCK_MAX=90000 CLAUDE_PROJECT_DIR="$D" bash "$PRE" 2>/dev/null); CODE=$?
expect "precompact: env band 50k-90k passes at 95k" 0 empty

newcase agent; transcript 200000
run "$PRE" "$(pc auto ',"agent_id":"a1"')"
expect "precompact: agent_id passes" 0 empty
expect_file "precompact: agent_id writes no flag" "$FLAG" absent

newcase malformed; transcript 200000
run "$PRE" 'not json {'
expect "precompact: malformed stdin exits 0" 0 empty
run "$PRE" ''
expect "precompact: empty stdin exits 0" 0 empty
TP="$D/missing.jsonl"
run "$PRE" "$(pc auto)"
expect "precompact: unreadable transcript exits 0" 0 empty
run "$INJ" 'not json {'
expect "inject: malformed stdin exits 0 silently" 0 empty
run "$CLR" 'not json {'
expect "clear: malformed stdin exits 0 silently" 0 empty

newcase inject; mkdir -p "$(dirname "$FLAG")"
run "$INJ" "$(ev UserPromptSubmit)"
expect "inject: no flag, no output" 0 empty
: > "$FLAG"
run "$INJ" "$(ev UserPromptSubmit)"
expect "inject: flag gives the message on UserPromptSubmit" 0 message
run "$INJ" "$(ev UserPromptSubmit)"
expect "inject: UserPromptSubmit emits again on the next prompt" 0 message
run "$INJ" "$(ev UserPromptSubmit ',"agent_id":"a1"')"
expect "inject: agent_id stays silent" 0 empty

newcase throttle; mkdir -p "$(dirname "$FLAG")"; : > "$FLAG"
i=1; silent_ok=true
while [ $i -le 11 ]; do
  run "$INJ" "$(ev PostToolUse ',"tool_name":"Read"')"
  case $i in
    1)  expect "inject: PostToolUse emits on the 1st call after the flag" 0 message ;;
    11) expect "inject: PostToolUse emits on the 11th call" 0 message ;;
    *)  { [ "$CODE" -eq 0 ] && [ -z "$OUT" ]; } || silent_ok=false ;;
  esac
  i=$((i + 1))
done
if $silent_ok; then ok "inject: PostToolUse silent on calls 2-10"; else bad "inject: PostToolUse throttle" "a call between 2 and 10 emitted or failed"; fi

for e in PostCompact SessionStart SessionEnd; do
  newcase "clear-$e"; mkdir -p "$(dirname "$FLAG")"; : > "$FLAG"; echo 3 > "$FLAG.count"
  if [ "$e" = SessionStart ]; then run "$CLR" "$(ev "$e" ',"source":"compact"')"; else run "$CLR" "$(ev "$e")"; fi
  expect "clear: $e exits 0 silently" 0 empty
  expect_file "clear: $e removes the flag" "$FLAG" absent
  expect_file "clear: $e removes the counter" "$FLAG.count" absent
done
newcase clear-resume; mkdir -p "$(dirname "$FLAG")"; : > "$FLAG"
run "$CLR" "$(ev SessionStart ',"source":"resume"')"
expect_file "clear: SessionStart resume keeps the flag" "$FLAG" present
run "$CLR" "$(ev PostCompact ',"agent_id":"a1"')"
expect_file "clear: agent_id keeps the flag" "$FLAG" present

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
