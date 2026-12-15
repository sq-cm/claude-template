#!/usr/bin/env bash
# Regression test for Vault/Scripts/update.sh: pins which branch tips, files,
# rebase state and update-check state file each exit path leaves behind.
# Runs the real update.sh, committed into throwaway clones under $T.
# git-dfs-guard.sh, migrate-notes-to-inbox.sh and migrate-to-workspace.sh are
# recording stubs there: each only appends its name and arguments to a log.
# Set UPDATE_SCRIPT to test another copy of update.sh; it still runs only
# inside the clones, behind the same isolation guard.

set -u

for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

SUBJECT="${UPDATE_SCRIPT:-Vault/Scripts/update.sh}"
[ -f "$SUBJECT" ] || { echo "Cannot find $SUBJECT. Run this from the repo root."; exit 2; }
REAL_GIT="$(command -v git)" || { echo "git not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/update-transaction-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

# No user or system Git config, no hooks, signing, editor or background gc,
# and no transport except local files.
mkdir -p "$T/home" "$T/shim" "$T/seed/vault" || exit 2
export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$T/home/.gitconfig"
export GIT_ALLOW_PROTOCOL=file GIT_CEILING_DIRECTORIES="$T" GIT_EDITOR=:
cat > "$GIT_CONFIG_GLOBAL" <<'EOF'
[core]
	hooksPath = /dev/null
	autocrlf = false
[commit]
	gpgsign = false
[gc]
	auto = 0
[maintenance]
	auto = false
EOF
export STUB_LOG="$T/stubs.log" SHIM_LOG="$T/shim.log" SHIM_FAIL=""

# The Git shim fails calls whose arguments start with $SHIM_FAIL and passes
# every other call to the real git. Only run_shim puts it on PATH.
cat > "$T/shim/git" <<EOF
#!/usr/bin/env bash
case "\$*" in "\$SHIM_FAIL"*) echo "\$*" >> "\$SHIM_LOG"; exit 1 ;; esac
exec "$REAL_GIT" "\$@"
EOF
chmod +x "$T/shim/git"

setup_failed() { echo "fixture setup failed: $1"; exit 2; }

V=""
vg() { git -C "$V" "$@"; }
# commit_in <repo> <file> <text>: replace the file and commit it.
commit_in() {
  printf '%s\n' "$3" > "$1/$2" && git -C "$1" add -- "$2" && git -C "$1" commit -qm "change $2: $3" \
    || setup_failed "commit $2 in $1"
}

# Seed, copied by every fixture: a bare origin, an upstream writer and a vault
# clone that has fetched once since cloning, so origin/main has a reflog.
seed() {
  local s="$T/seed" f
  git init -q --bare --template= "$s/origin.git" \
    && git -C "$s/origin.git" symbolic-ref HEAD refs/heads/main \
    && git init -q --template= "$s/vault" \
    && git -C "$s/vault" symbolic-ref HEAD refs/heads/main \
    && git -C "$s/vault" remote add origin "$s/origin.git" \
    && git -C "$s/vault" config user.name t && git -C "$s/vault" config user.email t@t \
    && mkdir -p "$s/vault/Vault/Scripts" "$s/vault/Vault/Memory" \
    && cp "$SUBJECT" "$s/vault/Vault/Scripts/update.sh" || return 1
  for f in git-dfs-guard.sh migrate-notes-to-inbox.sh migrate-to-workspace.sh; do
    printf '%s\n' '#!/usr/bin/env bash' 'echo "${0##*/}${*:+ $*}" >> "$STUB_LOG"' \
      > "$s/vault/Vault/Scripts/$f" || return 1
  done
  echo "Vault/Memory/.update-check-state" > "$s/vault/.gitignore"
  echo base > "$s/vault/shared.md"
  git -C "$s/vault" add . && git -C "$s/vault" commit -qm seed \
    && git -C "$s/vault" push -q origin main \
    && git clone -q --template= "$s/origin.git" "$s/up" \
    && git -C "$s/up" config user.name u && git -C "$s/up" config user.email u@u || return 1
  commit_in "$s/up" template.md one
  git -C "$s/up" push -q origin main \
    && git -C "$s/vault" fetch -q origin \
    && git -C "$s/vault" merge -q --ff-only origin/main \
    && git -C "$s/vault" checkout -q -b local/main || return 1
  commit_in "$s/vault" personal.md mine
}
seed || setup_failed seed

# fixture <name>: fresh repositories, vault on local/main with one personal commit.
fixture() {
  cp -R "$T/seed" "$T/$1" || setup_failed "$1"
  V="$T/$1/vault"; UP="$T/$1/up"; STATE="$V/Vault/Memory/.update-check-state"
  vg remote set-url origin "$T/$1/origin.git" \
    && git -C "$UP" remote set-url origin "$T/$1/origin.git" || setup_failed "$1"
}
# upstream <file> <text>: publish a template commit; sets TIP to it.
upstream() {
  commit_in "$UP" "$1" "$2"
  git -C "$UP" push -q origin main || setup_failed "push $1"
  TIP="$(git -C "$UP" rev-parse main)"
}
# conflict_fixture <name>: shared.md changed on both sides.
conflict_fixture() { fixture "$1"; commit_in "$V" shared.md local; upstream shared.md template; }

# under_t <path>: the path, or its parent if it does not exist, is inside $T.
under_t() {
  local d="$1"
  [ -n "$d" ] || return 1
  [ -d "$d" ] || d="$(dirname "$d")"
  d="$(cd "$d" 2>/dev/null && pwd -P)" || return 1
  case "$d/" in "$T"/*) return 0 ;; *) return 1 ;; esac
}
# Exits unless the repository update.sh would act on is inside $T.
require_isolated() {
  local top gitdir origin
  top="$(cd "$V" 2>/dev/null && git rev-parse --show-toplevel 2>/dev/null)"
  gitdir="$(cd "$V" 2>/dev/null && git rev-parse --absolute-git-dir 2>/dev/null)"
  origin="$(cd "$V" 2>/dev/null && git remote get-url origin 2>/dev/null)"
  if ! { under_t "$top" && under_t "$gitdir" && under_t "$origin"; }; then
    echo "ISOLATION FAILED: toplevel '$top', git dir '$gitdir' or origin '$origin' is outside $T"
    exit 1
  fi
}

in_progress() {
  local g="$V/.git"
  if [ -d "$g/rebase-merge" ] || [ -d "$g/rebase-apply" ]; then echo rebase
  elif [ -f "$g/MERGE_HEAD" ]; then echo merge
  else echo none; fi
}
# One key=value line each; the update-check state file is asserted separately.
snapshot() {
  echo "main=$(vg rev-parse main)"
  echo "local=$(vg rev-parse local/main)"
  echo "head=$(vg rev-parse HEAD)"
  echo "branch=$(vg symbolic-ref --short -q HEAD || echo detached)"
  echo "index=$(vg ls-files -s | git hash-object --stdin)"
  echo "files=$(cd "$V" && find . -name .git -prune -o -type f ! -name .update-check-state -exec cksum {} + | sort | git hash-object --stdin)"
  echo "progress=$(in_progress)"
}

RUN_PATH="$PATH"
OUT=""; CODE=0; BEFORE=""; AFTER=""; STUBS=""
# run [args]: the only place update.sh is started.
run() {
  require_isolated
  : > "$STUB_LOG"; : > "$SHIM_LOG"
  BEFORE="$(snapshot)"
  OUT=$(cd "$V" && PATH="$RUN_PATH" "$BASH" Vault/Scripts/update.sh "$@" 2>&1 </dev/null); CODE=$?
  AFTER="$(snapshot)"
  STUBS="$(tr '\n' ';' < "$STUB_LOG")"
}
# run_shim <git arguments to fail> [args]: one run with the Git shim on PATH.
run_shim() {
  SHIM_FAIL="$1"; shift
  RUN_PATH="$T/shim:$PATH"
  run "$@"
  RUN_PATH="$PATH"; SHIM_FAIL=""
}

failures=0
passes=0
ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }

was() { printf '%s\n' "$BEFORE" | sed -n "s/^$1=//p"; }
now() { printf '%s\n' "$AFTER" | sed -n "s/^$1=//p"; }
unchanged() { [ "$BEFORE" = "$AFTER" ]; }
says() { case "$OUT" in *"$1"*) return 0 ;; *) return 1 ;; esac; }
state_key() { sed -n "s/^$1=//p" "$STATE"; }
state_keys() { if [ -f "$STATE" ]; then sed 's/=.*//' "$STATE" | tr '\n' ' '; else echo absent; fi; }
# The fetch succeeded, so the state file holds exactly two keys.
stamped() {
  [ "$(state_keys)" = "last_check last_seen_origin " ] \
    && [ "$(state_key last_seen_origin)" = "$(vg rev-parse origin/main)" ] \
    && [ "$(state_key last_check)" -gt 0 ]
}
OLD_STATE="last_check=1
last_seen_origin=1111111111111111111111111111111111111111
retry_after=3600"
old_state() { printf '%s\n' "$OLD_STATE" > "$STATE"; }
# local/main is main plus the given number of replayed personal commits.
replayed() { [ "$(vg merge-base main local/main)" = "$(now main)" ] && [ "$(vg rev-list --count main..local/main)" = "$1" ]; }

ALL_STUBS="git-dfs-guard.sh;migrate-notes-to-inbox.sh --hook;migrate-to-workspace.sh --hook;"
DFS_STUB="git-dfs-guard.sh;"

# --- The isolation guard itself ---
fixture guard
check "guard: accepts a fixture" '( require_isolated ) >/dev/null'
vg remote set-url origin /outside/origin.git
check "guard: refuses an origin outside the temp root" '! ( require_isolated ) >/dev/null'
V="$T/home"
check "guard: refuses a directory that is not a repository" '! ( require_isolated ) >/dev/null'

# --- Exit 0: clean updates ---
for mode in manual unattended; do
  fixture "clean-$mode"
  upstream template.md two
  if [ "$mode" = unattended ]; then run --unattended; else run; fi
  check "clean $mode: exit 0" '[ "$CODE" -eq 0 ] && says "**Template updated.**"'
  check "clean $mode: main is the new template tip" '[ "$(now main)" = "$TIP" ] && [ "$(was main)" != "$TIP" ]'
  check "clean $mode: personal commit replayed on main" 'replayed 1 && [ "$(cat "$V/personal.md")" = mine ]'
  check "clean $mode: template change in the working tree" '[ "$(cat "$V/template.md")" = two ]'
  check "clean $mode: on local/main, clean, nothing in progress" '[ "$(now branch)" = local/main ] && [ -z "$(vg status --porcelain)" ] && [ "$(now progress)" = none ]'
  check "clean $mode: incoming commit listed" 'says "- $(vg rev-parse --short main) change template.md: two"'
  check "clean $mode: guard and both migrations called in order" '[ "$STUBS" = "$ALL_STUBS" ]'
  check "clean $mode: state file stamped" 'stamped'
done

fixture clean-from-main
upstream template.md two
vg checkout -q main
run
check "clean manual from main: exit 0, ends on local/main" '[ "$CODE" -eq 0 ] && [ "$(was branch)" = main ] && [ "$(now branch)" = local/main ]'
check "clean manual from main: both branches updated" '[ "$(now main)" = "$TIP" ] && replayed 1'

# --- Exit 9: nothing to pull ---
for mode in manual unattended; do
  fixture "same-$mode"
  old_state
  if [ "$mode" = unattended ]; then run --unattended; else run; fi
  check "unchanged $mode: exit 9" '[ "$CODE" -eq 9 ] && says "Already up to date"'
  check "unchanged $mode: nothing moved" 'unchanged'
  check "unchanged $mode: only the guard called" '[ "$STUBS" = "$DFS_STUB" ]'
  check "unchanged $mode: state file restamped, retry_after dropped" 'stamped'
done

# --- Exit 5: dirty tree ---
fixture dirty-tracked
upstream template.md two
echo edited > "$V/shared.md"
run
check "dirty tracked file: exit 5, file named" '[ "$CODE" -eq 5 ] && says " M shared.md"'
check "dirty tracked file: nothing moved, edit kept" 'unchanged && [ "$(cat "$V/shared.md")" = edited ]'
check "dirty tracked file: only the guard called, no state file" '[ "$STUBS" = "$DFS_STUB" ] && [ "$(state_keys)" = absent ]'

fixture dirty-untracked
upstream template.md two
echo new > "$V/untracked.md"
run --unattended
check "dirty untracked file, unattended: exit 5, file named" '[ "$CODE" -eq 5 ] && says "?? untracked.md"'
check "dirty untracked file, unattended: nothing moved, no state file" 'unchanged && [ "$(state_keys)" = absent ]'

# --- Exit 4: rebase or merge already in progress ---
for op in rebase merge; do
  conflict_fixture "existing-$op"
  vg fetch -q origin
  vg "$op" origin/main >/dev/null 2>&1
  run
  check "existing $op: fixture is mid-$op" '[ "$(was progress)" = "$op" ]'
  check "existing $op: exit 4" '[ "$CODE" -eq 4 ] && says "already in progress"'
  check "existing $op: nothing moved, nothing called, no state file" 'unchanged && [ -z "$STUBS" ] && [ "$(state_keys)" = absent ]'
done

# --- Exit 6: fetch failure ---
fixture fetch-failed
vg remote set-url origin "$T/fetch-failed/missing.git"
run
check "fetch failure: exit 6" '[ "$CODE" -eq 6 ] && says "Failed to fetch from origin"'
check "fetch failure: nothing moved, no state file" 'unchanged && [ "$(state_keys)" = absent ]'
check "fetch failure: only the guard called" '[ "$STUBS" = "$DFS_STUB" ]'
old_state
run --unattended
check "fetch failure, unattended: exit 6, nothing moved" '[ "$CODE" -eq 6 ] && unchanged'
check "fetch failure, unattended: existing state file kept as is" '[ "$(cat "$STATE")" = "$OLD_STATE" ]'

# --- Exit 10: unattended away from local/main ---
for where in main topic detached; do
  fixture "off-$where"
  upstream template.md two
  case "$where" in
    main) vg checkout -q main; label="'main'" ;;
    topic) vg checkout -q -b topic; label="'topic'" ;;
    detached) vg checkout -q --detach; label="'a detached HEAD'" ;;
  esac
  run --unattended
  check "unattended on $where: exit 10, place named" '[ "$CODE" -eq 10 ] && says "this vault is on $label"'
  check "unattended on $where: nothing moved, nothing called, no state file" 'unchanged && [ -z "$STUBS" ] && [ "$(state_keys)" = absent ]'
done

# --- Exit 7: main cannot be moved safely ---
fixture diverged
vg checkout -q main
commit_in "$V" main-only.md stray
vg checkout -q local/main
upstream template.md two
run
check "main has its own commit: exit 7" '[ "$CODE" -eq 7 ] && says "Local main has commits that are not on local/main"'
check "main has its own commit: nothing moved" 'unchanged'
check "main has its own commit: only the guard called, state file stamped" '[ "$STUBS" = "$DFS_STUB" ] && stamped'

fixture rewritten
git -C "$UP" reset -q --hard HEAD~1
commit_in "$UP" template.md rewritten
git -C "$UP" push -qf origin main || setup_failed "force push"
run
check "upstream rewrite: exit 7" '[ "$CODE" -eq 7 ] && says "was rewritten"'
check "upstream rewrite: nothing moved" 'unchanged'
check "upstream rewrite: only the guard called, state file stamped" '[ "$STUBS" = "$DFS_STUB" ] && stamped'

# --- Realignment: main holds a personal commit that local/main also has ---
for start in local/main main; do
  fixture "realign-${start%%/*}"
  vg branch -f main local/main
  upstream template.md two
  vg checkout -q "$start"
  run
  check "realign from $start: exit 0, reported" '[ "$CODE" -eq 0 ] && says "Realigned main with the template"'
  check "realign from $start: main is the template tip" '[ "$(now main)" = "$TIP" ]'
  check "realign from $start: personal commit kept on local/main" 'replayed 1 && [ "$(cat "$V/personal.md")" = mine ] && [ "$(now branch)" = local/main ]'
done
check "realign from main: switch reported" 'says "Switched to local/main."'

fixture realign-same
BASE="$(vg rev-parse origin/main)"
vg branch -f main local/main
run
check "realign, no template change: exit 9, reported" '[ "$CODE" -eq 9 ] && says "Realigned main with the template"'
check "realign, no template change: main moved back to the template" '[ "$(now main)" = "$BASE" ] && [ "$(was main)" != "$BASE" ]'
check "realign, no template change: local/main and files untouched" '[ "$(now local)" = "$(was local)" ] && [ "$(now files)" = "$(was files)" ]'
check "realign, no template change: state file stamped" 'stamped'

# --- Exit 8, interactive: conflict left for the user, then finished ---
conflict_fixture conflict-manual
run
check "manual conflict: exit 8, file named" '[ "$CODE" -eq 8 ] && says "CONFLICTS:
shared.md"'
check "manual conflict: rebase left in progress with shared.md unmerged" '[ "$(now progress)" = rebase ] && [ "$(vg diff --name-only --diff-filter=U)" = shared.md ]'
check "manual conflict: main updated, local/main tip not moved" '[ "$(now main)" = "$TIP" ] && [ "$(now local)" = "$(was local)" ]'
check "manual conflict: only the guard called, state file stamped" '[ "$STUBS" = "$DFS_STUB" ] && stamped'
run
check "manual conflict, rerun mid-rebase: exit 4, nothing moved" '[ "$CODE" -eq 4 ] && unchanged'
vg rebase --abort
run
check "manual conflict, rerun after abort: pending update detected" 'says "Finishing an earlier update whose rebase was cancelled."'
check "manual conflict, rerun after abort: conflicts again, exit 8" '[ "$CODE" -eq 8 ] && [ "$(now progress)" = rebase ]'
vg rebase --abort
vg reset -q --hard HEAD~1
run
check "pending update without the conflict: exit 0, finished" '[ "$CODE" -eq 0 ] && says "Finishing an earlier update" && replayed 1'
check "pending update without the conflict: skipped commit listed" 'says "change shared.md: template"'

# --- Exit 8, unattended: conflict cancelled and rolled back ---
conflict_fixture conflict-unattended
run --unattended
check "unattended conflict: exit 8, file named" '[ "$CODE" -eq 8 ] && says "CONFLICTS (auto-cancelled — run /update to resolve interactively):
shared.md"'
check "unattended conflict: main back at its tip before the run" '[ "$(now main)" = "$(was main)" ] && [ "$(now main)" != "$TIP" ]'
check "unattended conflict: local/main tip restored and checked out" '[ "$(now local)" = "$(was local)" ] && [ "$(now branch)" = local/main ]'
check "unattended conflict: index and file bytes restored" '[ "$(now index)" = "$(was index)" ] && [ "$(now files)" = "$(was files)" ]'
check "unattended conflict: no rebase left, no recovery failure" '[ "$(now progress)" = none ] && ! says "RECOVERY FAILED"'
check "unattended conflict: only the guard called, state file stamped" '[ "$STUBS" = "$DFS_STUB" ] && stamped'

fixture conflict-realigned
BASE="$(vg rev-parse origin/main)"
vg branch -f main local/main
commit_in "$V" shared.md local
upstream shared.md template
run --unattended
check "unattended conflict after realign: exit 8, realign reported" '[ "$CODE" -eq 8 ] && says "Realigned main with the template"'
check "unattended conflict after realign: main at the realigned tip, not its old one" '[ "$(now main)" = "$BASE" ] && [ "$(was main)" != "$BASE" ]'
check "unattended conflict after realign: local/main, files and index restored" '[ "$(now local)" = "$(was local)" ] && [ "$(now files)" = "$(was files)" ] && [ "$(now index)" = "$(was index)" ]'
check "unattended conflict after realign: no rebase left" '[ "$(now progress)" = none ]'

# --- Exit 8, unattended: recovery steps that fail (Git shim) ---
conflict_fixture rollback-fails
run_shim "branch -f main" --unattended
check "rollback fails: shim hit once, exit 8" '[ "$(wc -l < "$SHIM_LOG")" -eq 1 ] && [ "$CODE" -eq 8 ]'
check "rollback fails: diagnostic gives the recovery command" 'says "RECOVERY FAILED: could not reset main to $(was main) — run: git branch -f main $(was main)"'
check "rollback fails: main left at the template tip, rebase cancelled" '[ "$(now main)" = "$TIP" ] && [ "$(now progress)" = none ] && [ "$(now local)" = "$(was local)" ]'

conflict_fixture abort-fails
run_shim "rebase --abort" --unattended
check "abort fails: shim hit once, exit 8" '[ "$(wc -l < "$SHIM_LOG")" -eq 1 ] && [ "$CODE" -eq 8 ]'
check "abort fails: diagnostic" 'says "RECOVERY FAILED: git rebase --abort did not complete"'
check "abort fails: rebase still in progress, main rolled back" '[ "$(now progress)" = rebase ] && [ "$(now main)" = "$(was main)" ]'

# --- Exit 8, unattended: rebase cannot start because another process holds the index ---
fixture rebase-blocked
upstream template.md two
: > "$V/.git/index.lock"
run --unattended
check "rebase cannot start: exit 8, reported" '[ "$CODE" -eq 8 ] && says "Rebase could not start" && ! says "RECOVERY FAILED"'
check "rebase cannot start: main rolled back, nothing moved" 'unchanged && [ "$(now main)" != "$TIP" ]'
check "rebase cannot start: only the guard called, state file stamped" '[ "$STUBS" = "$DFS_STUB" ] && stamped'

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
