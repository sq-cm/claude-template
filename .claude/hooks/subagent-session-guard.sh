#!/usr/bin/env bash
# Depth-1 backstop: inside a sub-agent, blocks dispatch (`Agent`, `Task`) and the
# session tools (start, hand off). Every other tool, and every call from the main
# session, passes. hooks.md says `agent_id` identifies the subagent or
# in-process teammate the hook fires in. It is absent in the main session and
# in `--agent` sessions (not in docs; observed on macOS, Claude Code 2.1.346:
# an `--agent` main thread sends `agent_type` but no `agent_id`, and a
# sub-agent it spawns sends both). The tool-name check is exact, so near-names such as
# `TaskUpdate` pass whatever the settings.json matcher catches.
# Exit 2 blocks the call and feeds stderr back to the sub-agent.

INPUT=$(cat)

DISPATCH_MSG='Blocked: sub-agents do not dispatch other agents. Return a fan-out spec in your reply instead; the Orchestrator dispatches (Sub-Agent Architecture SOP § Constraint).'
SESSION_MSG='Blocked: sub-agents do not start, propose or hand off sessions. Say in your reply what session you think is needed and why; the Orchestrator decides with the user (Sub-Agent Architecture SOP § Constraint).'

if command -v jq >/dev/null 2>&1; then
    AGENT_ID=$(printf '%s' "$INPUT" | jq -r '.agent_id // empty' 2>/dev/null)
    [ -n "$AGENT_ID" ] || exit 0
    TOOL=$(printf '%s' "$INPUT" | jq -r '.tool_name // empty' 2>/dev/null)
else
    # No jq: match key/value shapes, not bare strings. A key must follow `{` or
    # `,`; a quote inside a JSON string value is always escaped (`\"`), so prompt
    # text that mentions "agent_id" or "tool_name" cannot match. Residual risk: a
    # nested `agent_id` key inside tool_input also matches. None of the four
    # guarded tools takes one, and if one ever did the guard would block (fail
    # closed), which is the safer side for a depth backstop.
    AGENT_RE='[{,][[:space:]]*"agent_id"[[:space:]]*:[[:space:]]*"[^"]'
    [[ $INPUT =~ $AGENT_RE ]] || exit 0
    TOOL_RE='[{,][[:space:]]*"tool_name"[[:space:]]*:[[:space:]]*"([^"]*)"[[:space:]]*[,}]'
    [[ $INPUT =~ $TOOL_RE ]] || exit 0
    TOOL=${BASH_REMATCH[1]}
fi

case "$TOOL" in
    Agent|Task) echo "$DISPATCH_MSG" >&2; exit 2 ;;
    mcp__ccd_session__start_session|mcp__ccd_session__hand_off_to_session) echo "$SESSION_MSG" >&2; exit 2 ;;
esac

exit 0
