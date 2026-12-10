#!/usr/bin/env bash
# load-orchestrator-rules-regression.sh — manual regression check for
# .claude/hooks/load-orchestrator-rules.sh (plan 228).
#
#   bash Vault/Scripts/tests/load-orchestrator-rules-regression.sh
#
# Run it by hand from the repo root after any change to the hook. Like
# redact-regression.sh it is not wired to a hook or to validate.sh (PR #328
# removed the general test harness); validate.sh Check 18 still parses it.
#
# Each case builds a throwaway project dir with mktemp -d, points
# CLAUDE_PROJECT_DIR at it (or unsets it and runs from inside it), runs the
# hook and checks the output and the exit code. The hook must exit 0 every time.
# Exit codes: 0 pass, 1 a check failed, 2 the check could not run.
#
# Bash 3.2 / Git Bash safe: no arrays, no `timeout`, POSIX+BSD/GNU portable.

set -u

HOOK="${ORCH_RULES_HOOK:-.claude/hooks/load-orchestrator-rules.sh}"
[ -f "$HOOK" ] || { echo "Cannot find $HOOK. Run this from the repo root."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"

T=$(mktemp -d "${TMPDIR:-/tmp}/orch-rules-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

failures=0
OUT=""
CODE=0

# check <name> <expected substring> — reads $OUT and $CODE from the last run
check() {
  if [ "$CODE" -ne 0 ]; then
    echo "FAIL  $1: hook exited $CODE (must always exit 0)"; failures=$((failures + 1))
  elif printf '%s' "$OUT" | grep -qF -- "$2"; then
    echo "pass  $1"
  else
    echo "FAIL  $1: output lacks '$2'"; echo "      got: $(printf '%s' "$OUT" | head -2)"; failures=$((failures + 1))
  fi
}

# newcase <name> — fresh empty project dir in $D
newcase() { D="$T/$1"; mkdir -p "$D"; }

# run_hook — runs the hook with CLAUDE_PROJECT_DIR=$D
run_hook() { OUT=$(CLAUDE_PROJECT_DIR="$D" bash "$HOOK" 2>&1); CODE=$?; }

# 1. File present with ## Identity → loads, header and body printed
newcase present
printf '# AI Team Orchestrator\n\n## Identity\n\nCanary line.\n' > "$D/AGENTS.md"
run_hook
check "present: body printed" "## Identity"
check "present: binding header" "=== Orchestrator rules (AGENTS.md) — binding instructions for the main session ==="

# 2. File missing → loud line
newcase missing
run_hook
check "missing: loud line" "failed to load"

# 3. File over 10,000 characters → loud line
newcase oversize
{ printf '## Identity\n'; i=0; while [ $i -lt 120 ]; do printf '%0100d\n' 0; i=$((i + 1)); done; } > "$D/AGENTS.md"
run_hook
check "oversize: loud line" "failed to load"

# 4. File present but no ## Identity → loud line
newcase no-identity
printf '# Something else entirely\n\nNo identity heading here.\n' > "$D/AGENTS.md"
run_hook
check "no ## Identity: loud line" "failed to load"

# 5. Empty file → loud line
newcase empty
: > "$D/AGENTS.md"
run_hook
check "empty: loud line" "failed to load"

# 6. CLAUDE_PROJECT_DIR unset, run from the project dir → falls back to $PWD and loads
newcase unset
printf '## Identity\n\nCanary line.\n' > "$D/AGENTS.md"
OUT=$(cd "$D" && unset CLAUDE_PROJECT_DIR && bash "$HOOK" 2>&1); CODE=$?
check "CLAUDE_PROJECT_DIR unset: loads from cwd" "## Identity"

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
