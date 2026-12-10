#!/usr/bin/env bash

set -u

HOOK="${ORCH_RULES_HOOK:-.claude/hooks/load-orchestrator-rules.sh}"
[ -f "$HOOK" ] || { echo "Cannot find $HOOK. Run this from the repo root."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"

T=$(mktemp -d "${TMPDIR:-/tmp}/orch-rules-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

failures=0
OUT=""
CODE=0

check() {
  if [ "$CODE" -ne 0 ]; then
    echo "FAIL  $1: hook exited $CODE (must always exit 0)"; failures=$((failures + 1))
  elif printf '%s' "$OUT" | grep -qF -- "$2"; then
    echo "pass  $1"
  else
    echo "FAIL  $1: output lacks '$2'"; echo "      got: $(printf '%s' "$OUT" | head -2)"; failures=$((failures + 1))
  fi
}

newcase() { D="$T/$1"; mkdir -p "$D"; }

run_hook() { OUT=$(CLAUDE_PROJECT_DIR="$D" bash "$HOOK" 2>&1); CODE=$?; }

newcase present
printf '# AI Team Orchestrator\n\n## Identity\n\nCanary line.\n' > "$D/AGENTS.md"
run_hook
check "present: body printed" "## Identity"
check "present: binding header" "=== Orchestrator rules (AGENTS.md) — binding instructions for the main session ==="

newcase missing
run_hook
check "missing: loud line" "failed to load"

newcase oversize
{ printf '## Identity\n'; i=0; while [ $i -lt 120 ]; do printf '%0100d\n' 0; i=$((i + 1)); done; } > "$D/AGENTS.md"
run_hook
check "oversize: loud line" "failed to load"

newcase no-identity
printf '# Something else entirely\n\nNo identity heading here.\n' > "$D/AGENTS.md"
run_hook
check "no ## Identity: loud line" "failed to load"

newcase empty
: > "$D/AGENTS.md"
run_hook
check "empty: loud line" "failed to load"

newcase unset
printf '## Identity\n\nCanary line.\n' > "$D/AGENTS.md"
OUT=$(cd "$D" && unset CLAUDE_PROJECT_DIR && bash "$HOOK" 2>&1); CODE=$?
check "CLAUDE_PROJECT_DIR unset: loads from cwd" "## Identity"

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
