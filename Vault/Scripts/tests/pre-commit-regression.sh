#!/usr/bin/env bash
# Regression test for .githooks/pre-commit: new files under Workspace/ pass;
# edits or deletes of tracked Workspace/ seed files and any path outside
# Workspace/ are blocked. Runs the hook inside a throwaway temp repo.

set -u

unset CLAUDE_TEMPLATE_MAINTAINER
for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

HOOK="${PRE_COMMIT_HOOK:-.githooks/pre-commit}"
[ -f "$HOOK" ] || { echo "Cannot find $HOOK. Run this from the repo root."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"

T=$(mktemp -d "${TMPDIR:-/tmp}/pre-commit-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

D="$T/repo"
mkdir -p "$D/Workspace/Projects/Template" "$D/Vault" || exit 2
git -C "$D" init -q 2>/dev/null || { echo "git init failed"; exit 2; }
echo seed > "$D/Workspace/Projects/Template/CONTEXT.md"
echo seed > "$D/Workspace/Projects/Template/README.md"
echo rule > "$D/Vault/rule.md"
git -C "$D" add -A && git -C "$D" -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null commit -qm seed || { echo "seed commit failed"; exit 2; }

failures=0
passes=0
OUT=""
CODE=0

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

run() { OUT=$(cd "$D" && bash "$HOOK" 2>&1); CODE=$?; }
reset() { git -C "$D" reset -q --hard && git -C "$D" clean -qfd; }

expect() {
  if [ "$CODE" -ne "$2" ]; then bad "$1" "exit $CODE, expected $2: $(printf '%s' "$OUT" | head -1)"; return; fi
  case "$OUT" in *"$3"*) ;; *) bad "$1" "output lacks '$3': $(printf '%s' "$OUT" | head -1)"; return ;; esac
  ok "$1"
}

run
expect "nothing staged: passes" 0 ""

echo edit >> "$D/Workspace/Projects/Template/CONTEXT.md"
git -C "$D" add -A
run
expect "edit to tracked Workspace/ seed: blocked" 1 "- Workspace/Projects/Template/CONTEXT.md"
expect "edit to tracked Workspace/ seed: message names the rule" 1 "Shared starter files in Workspace/ are maintainer-only."
reset

git -C "$D" rm -q "Workspace/Projects/Template/README.md"
run
expect "delete of tracked Workspace/ seed: blocked" 1 "- Workspace/Projects/Template/README.md"
reset

mkdir -p "$D/Workspace/Projects/Client A"
echo new > "$D/Workspace/Projects/Client A/CONTEXT.md"
git -C "$D" add -A
run
expect "new file under Workspace/: passes" 0 ""
reset

echo edit >> "$D/Vault/rule.md"
git -C "$D" add -A
run
expect "path outside Workspace/: blocked" 1 "- Vault/rule.md"
reset

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
