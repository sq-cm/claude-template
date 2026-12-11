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

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
