#!/usr/bin/env bash
# Claude Code adds `agent_id` to the hook input only inside a sub-agent or
# in-process teammate, so the main session and `--agent` sessions pass.
# Exit 2 blocks the call and feeds stderr back to the sub-agent.

INPUT=$(cat)

MSG='Blocked: sub-agents do not start, propose or hand off sessions. Say in your reply what session you think is needed and why; the Orchestrator decides with the user (Sub-Agent Architecture SOP § Constraint).'

if ! command -v jq >/dev/null 2>&1; then
    case "$INPUT" in
        *'"agent_id"'*) echo "$MSG" >&2; exit 2 ;;
    esac
    exit 0
fi

AGENT_ID=$(printf '%s' "$INPUT" | jq -r '.agent_id // empty' 2>/dev/null)

if [ -n "$AGENT_ID" ]; then
    echo "$MSG" >&2
    exit 2
fi

exit 0
