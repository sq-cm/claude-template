#!/usr/bin/env bash
# Regression test for .claude/hooks/update-check.sh: a failed fetch keeps the
# previous last_seen_origin and retries after 1 h; a successful fetch, or a
# state file in update.sh's two-key format, keeps the 24 h window; the
# git-dfs-guard clean-case string is recognised only when it ends the output;
# model-choices.sh apply runs at every session start and never fails the hook.
# Runs the hook against a throwaway fixture repo with no update.sh, so the
# real vault's state file and update.sh are never touched.

set -u

unset CLAUDE_TEMPLATE_MAINTAINER
for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

HOOK="${UPDATE_CHECK_HOOK:-.claude/hooks/update-check.sh}"
GUARD="${DFS_GUARD_SCRIPT:-Vault/Scripts/git-dfs-guard.sh}"
[ -f "$HOOK" ] && [ -f "$GUARD" ] || { echo "Cannot find $HOOK or $GUARD. Run this from the repo root."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found"; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "jq not found (the hook needs it to reach the fetch)"; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"

T=$(mktemp -d "${TMPDIR:-/tmp}/update-check-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

D="$T/vault"
O="$T/origin.git"
mkdir -p "$D/Vault/Scripts" "$D/Vault/Memory" || exit 2
cp "$GUARD" "$D/Vault/Scripts/git-dfs-guard.sh" || exit 2
git init -q --bare "$O" 2>/dev/null || { echo "git init --bare failed"; exit 2; }
git -C "$D" init -q 2>/dev/null || { echo "git init failed"; exit 2; }
printf '%s\n' "Vault/Memory/" > "$D/.gitignore"
echo original > "$D/b.md"
git -C "$D" add .gitignore b.md Vault/Scripts/git-dfs-guard.sh \
  && git -C "$D" -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null -c commit.gpgsign=false commit -qm seed \
  && git -C "$D" branch -M main \
  && git -C "$D" branch local/main \
  && git -C "$D" remote add origin "$O" \
  && git -C "$D" push -q origin main 2>/dev/null \
  || { echo "fixture setup failed"; exit 2; }
ORIGIN_MAIN="$(git -C "$O" rev-parse main)"

STATE="$D/Vault/Memory/.update-check-state"
ERRLOG="$D/Vault/Memory/update-check-errors.md"
PREV="1111111111111111111111111111111111111111"

failures=0
passes=0
OUT=""
CODE=0

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }

run() { OUT=$(cd "$T" && CLAUDE_PROJECT_DIR="$D" bash "$HOOK" 2>&1); CODE=$?; }
key() { sed -n "s/^$1=//p" "$STATE" | head -1; }
ago() { echo $(( $(date +%s) - $1 )); }
# write_state <last_check> <origin> [retry_after]
write_state() {
  { printf 'last_check=%s\nlast_seen_origin=%s\n' "$1" "$2"
    if [ -n "${3:-}" ]; then printf 'retry_after=%s\n' "$3"; fi; } > "$STATE"
}
# A throttled run leaves last_check alone; a re-check stamps it to now.
rechecked() { [ "$(key last_check)" != "$1" ]; }

check "fixture has no update.sh to call" '[ ! -e "$D/Vault/Scripts/update.sh" ]'

# Failed fetch: origin URL points at a missing path.
git -C "$D" remote set-url origin "$T/missing.git"
write_state 1 "$PREV"
run
check "failed fetch: exit 0, silent" '[ "$CODE" -eq 0 ] && [ -z "$OUT" ]'
check "failed fetch: previous origin kept" '[ "$(key last_seen_origin)" = "$PREV" ]'
check "failed fetch: retry_after=3600" '[ "$(key retry_after)" = 3600 ]'
check "failed fetch: logged" 'grep -q "fetch failed" "$ERRLOG"'

LC=$(ago 1800); write_state "$LC" "$PREV" 3600
run
check "failed fetch, 30 min later: throttled" '[ "$CODE" -eq 0 ] && ! rechecked "$LC"'

LC=$(ago 7200); write_state "$LC" "$PREV" 3600
run
check "failed fetch, 2 h later: re-checks" '[ "$CODE" -eq 0 ] && rechecked "$LC"'

LC=$(ago 1000); write_state "$LC" "$PREV" 0900
run
check "leading-zero retry_after read as base 10" '[ "$CODE" -eq 0 ] && rechecked "$LC"'

# Successful fetch.
git -C "$D" remote set-url origin "$O"
write_state 1 "$PREV" 3600
run
check "successful fetch: exit 0" '[ "$CODE" -eq 0 ]'
check "successful fetch: last_seen_origin is origin/main" '[ "$(key last_seen_origin)" = "$ORIGIN_MAIN" ]'
check "successful fetch: 24 h window (no retry_after)" '[ -z "$(key retry_after)" ]'

LC=$(ago 7200); sed "s/^last_check=.*/last_check=$LC/" "$STATE" > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
run
check "successful fetch, 2 h later: throttled" '! rechecked "$LC"'

# update.sh's two-key format: 24 h window.
LC=$(ago 7200); write_state "$LC" "$ORIGIN_MAIN"
run
check "two-key state, 2 h old: throttled" '! rechecked "$LC"'
LC=$(ago 90000); write_state "$LC" "$ORIGIN_MAIN"
run
check "two-key state, 25 h old: re-checks" 'rechecked "$LC"'
LC=$(ago 7200); write_state "$LC" "$ORIGIN_MAIN" abc
run
check "non-numeric retry_after: 24 h window" '! rechecked "$LC"'

# git-dfs-guard output handling.
rm -f "$ERRLOG"
write_state 1 "$ORIGIN_MAIN"
run
check "dfs clean case: not logged" '! grep -q "git-dfs-guard" "$ERRLOG" 2>/dev/null'

echo edited > "$D/b 2.md"
write_state 1 "$ORIGIN_MAIN"
run
check "dfs kept twin: logged, not swallowed" 'grep -q "kept b 2.md" "$ERRLOG" 2>/dev/null'
check "dfs kept twin: both files still there" '[ -f "$D/b 2.md" ] && [ -f "$D/b.md" ]'
rm -f "$D/b 2.md"

# model-choices.sh apply runs at every session start (plan 242), the throttled
# and mid-rebase paths included, and never fails the hook. A recording stub
# stands in for the script; $T/choices-rc sets its exit code.
CHOICES_LOG="$T/choices.log"
cat > "$D/Vault/Scripts/model-choices.sh" <<EOF
#!/usr/bin/env bash
echo "\$*" >> "$CHOICES_LOG"
echo "stub said this"
exit "\$(cat "$T/choices-rc" 2>/dev/null || echo 0)"
EOF
applied_once() { [ "$(cat "$CHOICES_LOG" 2>/dev/null)" = apply ]; }

: > "$CHOICES_LOG"; write_state 1 "$ORIGIN_MAIN"
run
check "choices: applied on a full check" '[ "$CODE" -eq 0 ] && applied_once'
check "choices: script output kept out of the context" '[ -z "$OUT" ]'

: > "$CHOICES_LOG"; LC=$(ago 60); write_state "$LC" "$ORIGIN_MAIN"
run
check "choices: applied on a throttled start" '[ "$CODE" -eq 0 ] && ! rechecked "$LC" && applied_once'

: > "$CHOICES_LOG"; rm -f "$ERRLOG"; write_state 1 "$ORIGIN_MAIN"
mkdir "$D/.git/rebase-merge"
run
rmdir "$D/.git/rebase-merge"
check "choices: applied mid-rebase" '[ "$CODE" -eq 0 ] && applied_once && grep -q "mid-rebase" "$ERRLOG"'

: > "$CHOICES_LOG"; rm -f "$ERRLOG"; echo 2 > "$T/choices-rc"; LC=$(ago 60); write_state "$LC" "$ORIGIN_MAIN"
run
rm -f "$T/choices-rc"
check "choices: a failed apply still exits 0, silent" '[ "$CODE" -eq 0 ] && [ -z "$OUT" ] && applied_once'
check "choices: a failed apply is logged with its output" 'grep -q "model-choices.sh apply failed (exit 2): stub said this" "$ERRLOG"'

: > "$CHOICES_LOG"; LC=$(ago 60); write_state "$LC" "$ORIGIN_MAIN"
LOCK_BLOB="$(echo planted | git -C "$D" hash-object -w --stdin)" && git -C "$D" update-ref refs/vault/update-lock "$LOCK_BLOB"
run
git -C "$D" update-ref -d refs/vault/update-lock
check "choices: not applied while an update holds the lock" '[ "$CODE" -eq 0 ] && [ ! -s "$CHOICES_LOG" ]'

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
