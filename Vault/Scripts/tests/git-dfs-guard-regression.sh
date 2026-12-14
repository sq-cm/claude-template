#!/usr/bin/env bash
# Regression test for Vault/Scripts/git-dfs-guard.sh: a " N" twin is removed
# only when it is identical to its original; a twin that differs is kept and
# reported. Runs a copy of the script inside a throwaway temp repo.

set -u

unset CLAUDE_TEMPLATE_MAINTAINER
for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

SRC_SCRIPT="${DFS_GUARD_SCRIPT:-Vault/Scripts/git-dfs-guard.sh}"
[ -f "$SRC_SCRIPT" ] || { echo "Cannot find $SRC_SCRIPT. Run this from the repo root."; exit 2; }
SRC_SCRIPT="$(cd "$(dirname "$SRC_SCRIPT")" && pwd)/$(basename "$SRC_SCRIPT")"

T=$(mktemp -d "${TMPDIR:-/tmp}/git-dfs-guard-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

D="$T/repo"
mkdir -p "$D" || exit 2
git -C "$D" init -q 2>/dev/null || { echo "git init failed"; exit 2; }
echo same > "$D/a.md"
echo original > "$D/b.md"
git -C "$D" add a.md b.md && git -C "$D" -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null commit -qm seed || { echo "seed commit failed"; exit 2; }

failures=0
passes=0
OUT=""
CODE=0

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

run() { OUT=$(cd "$D" && bash "$SRC_SCRIPT" 2>&1); CODE=$?; }

expect() {
  if [ "$CODE" -ne "$2" ]; then bad "$1" "exit $CODE, expected $2: $(printf '%s' "$OUT" | head -1)"; return; fi
  case "$OUT" in *"$3"*) ;; *) bad "$1" "output lacks '$3': $(printf '%s' "$OUT" | head -1)"; return ;; esac
  ok "$1"
}

check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }

run
expect "clean tree: summary string update-check.sh matches" 0 "removed 0 junk refs, 0 twin duplicates"

echo same > "$D/a 2.md"
run
expect "identical twin: counted as removed" 0 "removed 0 junk refs, 1 twin duplicates"
check "identical twin: file deleted" '[ ! -e "$D/a 2.md" ] && [ -f "$D/a.md" ]'

echo edited > "$D/b 2.md"
run
expect "different twin: kept line names the fix" 0 "git-dfs-guard: kept b 2.md — differs from b.md; compare the two, keep the right one and delete the other"
expect "different twin: summary counts it as kept" 0 "removed 0 junk refs, 0 twin duplicates; kept 1 that differ"
check "different twin: output does not end with the clean-case string" 'case "$OUT" in *"removed 0 junk refs, 0 twin duplicates") false ;; *) true ;; esac'
check "different twin: both files still there" '[ "$(cat "$D/b 2.md")" = edited ] && [ "$(cat "$D/b.md")" = original ]'

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
