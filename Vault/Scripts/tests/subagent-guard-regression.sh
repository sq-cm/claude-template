#!/usr/bin/env bash

set -u

HOOK="${SUBAGENT_GUARD_HOOK:-.claude/hooks/subagent-session-guard.sh}"
[ -f "$HOOK" ] || { echo "Cannot find $HOOK. Run this from the repo root."; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "jq not found; the hook's primary path needs it."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"
BASH_BIN="$BASH"

T=$(mktemp -d "${TMPDIR:-/tmp}/subagent-guard-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/nojq"
ln -s "$(command -v cat)" "$T/nojq/cat"
if PATH="$T/nojq" command -v jq >/dev/null 2>&1; then echo "Could not hide jq from PATH."; exit 2; fi

failures=0

ok()  { echo "pass  $1"; }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

# main <tool> <tool_input>: no agent_id, as in the main session.
# sub  <tool> <tool_input>: carries agent_id, as inside a sub-agent.
main() { printf '{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":%s}' "$1" "$2"; }
sub()  { printf '{"session_id":"s1","agent_id":"a1","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":%s}' "$1" "$2"; }
# late <tool> <tool_input>: sub-agent call with agent_id after tool_input.
late() { printf '{"session_id":"s1","hook_event_name":"PreToolUse","tool_name":"%s","tool_input":%s,"agent_id":"a1"}' "$1" "$2"; }

check() {
  [ "$3" = "$1" ] && ok "$2" || bad "$2" "exit $3, expected $1"
}

# both <expected exit> <main|sub> <tool> <tool_input>: runs the jq and no-jq paths.
both() {
  "$2" "$3" "$4" | "$BASH_BIN" "$HOOK" >/dev/null 2>&1
  check "$1" "$2 $3 $4" "$?"
  "$2" "$3" "$4" | env PATH="$T/nojq" "$BASH_BIN" "$HOOK" >/dev/null 2>&1
  check "$1" "no-jq: $2 $3 $4" "$?"
}

START=mcp__ccd_session__start_session
HANDOFF=mcp__ccd_session__hand_off_to_session
DISPATCH='{"description":"x","prompt":"do it","subagent_type":"general-purpose"}'
TRAP='{"description":"x","prompt":"check that \"agent_id\":\"a1\" and ,\"agent_id\": are handled; tool_name Agent"}'

both 0 main Agent "$DISPATCH"
both 0 main Task "$DISPATCH"
both 0 main Agent "$TRAP"
both 0 main "$START" '{"title":"x"}'
both 2 sub Agent "$DISPATCH"
both 2 sub Agent "$TRAP"
both 2 sub Task "$DISPATCH"
both 2 sub "$START" '{"title":"x"}'
both 2 sub "$HANDOFF" '{"title":"x"}'
both 0 sub TaskUpdate '{"taskId":"1","status":"done"}'
both 0 sub TaskCreate '{"subject":"x"}'
both 0 sub AgentOutput '{"id":"1"}'
both 0 sub Read '{"file_path":"README.md"}'
both 0 sub Read '{"file_path":"x","note":"\"tool_name\":\"Agent\","}'
both 2 late Agent "$DISPATCH"
both 0 late Read '{"file_path":"README.md"}'

# Block message names the right remedy.
msg=$(sub Agent "$DISPATCH" | "$BASH_BIN" "$HOOK" 2>&1 >/dev/null)
case "$msg" in *"fan-out spec"*) ok "Agent block message names the fan-out spec" ;; *) bad "Agent block message" "got: $msg" ;; esac
msg=$(sub "$START" '{}' | "$BASH_BIN" "$HOOK" 2>&1 >/dev/null)
case "$msg" in *"hand off sessions"*) ok "session block message unchanged" ;; *) bad "session block message" "got: $msg" ;; esac

# Spaced JSON on the no-jq path still blocks a real sub-agent call.
printf '{ "agent_id" : "a1", "tool_name" : "Agent", "tool_input" : {} }' | env PATH="$T/nojq" "$BASH_BIN" "$HOOK" >/dev/null 2>&1
check 2 "no-jq: spaced JSON sub Agent" "$?"

# Orca session starters through Bash and context-mode's shell ctx_execute.
# js <text>: the text as a JSON string (backslash, quote, newline, tab escaped).
js() {
  local s=$1
  s=${s//\\/\\\\}; s=${s//\"/\\\"}; s=${s//$'\n'/\\n}; s=${s//$'\t'/\\t}
  printf '"%s"' "$s"
}
CTX=mcp__plugin_context-mode_context-mode__ctx_execute
bashcmd() { printf '{"command":%s}' "$(js "$1")"; }
shellcode() { printf '{"language":%s,"code":%s}' "$(js "$1")" "$(js "$2")"; }

BLOCK_CMDS=(
  'orca agent launch --agent claude --prompt x --json'
  'MSYS_NO_PATHCONV=1 orca agent launch --agent claude --surface terminal --prompt "/handoff-load a.md" --json'
  '"$ORCA_CLI_COMMAND" agent launch --agent claude'
  '${ORCA_CLI_COMMAND:-orca} agent launch --agent claude'
  '/Applications/Orca.app/Contents/Resources/bin/orca worktree create --name t --agent codex'
  '"/Applications/My Apps/orca" agent launch'
  'cd x && orca claude-teams'
  'orca --environment e agent launch --agent claude'
  'orca worktree create --name t --agent=codex --prompt go'
  'env FOO=1 orca-dev agent launch'
  'echo "$(orca agent launch --agent claude)"'
  'true; orca.exe agent launch'
  $'ls\norca agent launch'
  'cd "$(pwd)" && orca agent launch --agent claude'
  'orca worktree create --name "$(date +%s)" --agent codex'
  'orca worktree create --name "`date`" --agent codex'
  'if true; then orca agent launch --agent claude; fi'
  'for x in 1; do orca claude-teams; done'
  '{ orca agent launch; }'
  '! orca agent launch'
  'x=$(orca agent launch --agent claude --json)'
  '(cd sub && orca agent launch)'
)
PASS_CMDS=(
  'rg "orca agent launch" README.md'
  'rg "x|orca agent launch" .claude/commands'
  "grep -n 'orca worktree create --agent' docs.md"
  'orca terminal list --json'
  'orca worktree create --name t --json'
  'echo orca agent launch'
  'orca tab create --url file:///x --json'
  'orca agent installed --json'
  'git log --oneline  # orca agent launch'
  'sed -n 1,5p orca-launch-notes.md'
  'echo "$(pwd)" "orca agent launch"'
  'x=$(orca terminal list --json) && echo "$x" | grep "agent launch"'
)
for c in "${BLOCK_CMDS[@]}"; do
  both 2 sub Bash "$(bashcmd "$c")"
  both 0 main Bash "$(bashcmd "$c")"
done
for c in "${PASS_CMDS[@]}"; do
  both 0 sub Bash "$(bashcmd "$c")"
done
both 2 sub "$CTX" "$(shellcode shell 'orca agent launch --agent claude')"
both 0 sub "$CTX" "$(shellcode python 'print("orca agent launch")')"
both 0 main "$CTX" "$(shellcode shell 'orca agent launch --agent claude')"
both 0 sub Bash "$(bashcmd 'ls -la')"
BATCH=mcp__plugin_context-mode_context-mode__ctx_batch
batch() { printf '{"commands":[%s,%s],"queries":[%s]}' "$(js "$1")" "$(js "$2")" "$(js "$3")"; }
both 2 sub "$BATCH" "$(batch 'git status' 'orca agent launch --agent claude' 'status')"
both 0 sub "$BATCH" "$(batch 'git status' 'orca terminal list --json' 'orca agent launch')"
both 0 main "$BATCH" "$(batch 'git status' 'orca agent launch --agent claude' 'status')"
# Over the 8 KB parse cap, orca plus a starter word blocks (fail closed).
LONG=$(printf 'echo word%.0s ' $(seq 1 900))
both 2 sub Bash "$(bashcmd "$LONG; rg 'orca agent launch' x")"
both 0 sub Bash "$(bashcmd "$LONG; rg 'nothing here' x")"
# Over the raw-input cap (2 x 8 KB + 4 KB), checked before any decoding.
HUGE=$(printf 'echo word%.0s ' $(seq 1 2200))
both 2 sub Bash "$(bashcmd "$HUGE; rg 'orca agent launch' x")"
both 2 sub "$CTX" "$(shellcode python "$HUGE orca agent launch")"
both 0 sub Bash "$(bashcmd "$HUGE; rg 'nothing here' x")"
both 2 sub "$CTX" "$(shellcode ksh 'orca agent launch --agent claude')"
both 2 sub Bash "$(bashcmd 'timeout 30 orca agent launch --agent claude')"
both 2 sub Bash "$(bashcmd 'timeout -k 5 30 orca claude-teams')"

msg=$(sub Bash "$(bashcmd 'orca agent launch --agent claude')" | "$BASH_BIN" "$HOOK" 2>&1 >/dev/null)
case "$msg" in *"hand off sessions"*) ok "Orca launch block message is the session message" ;; *) bad "Orca launch block message" "got: $msg" ;; esac

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
