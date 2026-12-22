#!/usr/bin/env bash
# Regression test for Vault/Scripts/update.sh: pins which branch tips, files,
# rebase state and update-check state file each exit path leaves behind.
# Runs the real update.sh, committed into throwaway clones under $T, and the
# real .claude/hooks/update-check.sh against those clones.
# git-dfs-guard.sh, migrate-notes-to-inbox.sh and migrate-to-workspace.sh are
# recording stubs there: each only appends its name and arguments to a log.
# Set UPDATE_SCRIPT or UPDATE_CHECK_HOOK to test another copy; it still runs
# only against the clones, behind the same isolation guard.

set -u

unset CLAUDE_TEMPLATE_MAINTAINER
for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

SUBJECT="${UPDATE_SCRIPT:-Vault/Scripts/update.sh}"
HOOK="${UPDATE_CHECK_HOOK:-.claude/hooks/update-check.sh}"
[ -f "$SUBJECT" ] && [ -f "$HOOK" ] || { echo "Cannot find $SUBJECT or $HOOK. Run this from the repo root."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"
command -v jq >/dev/null 2>&1 || { echo "jq not found (the hook needs it to reach the fetch)"; exit 2; }
# On macOS /usr/bin/git is a launcher that doubles the cost of every call.
if [ "$(uname -s)" = Darwin ]; then PATH="$(git --exec-path):$PATH"; fi
REAL_GIT="$(command -v git)" || { echo "git not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/update-transaction-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
PARTS=""
trap 'kill $PARTS 2>/dev/null; rm -rf "$T"' EXIT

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
export STUB_LOG="$T/stubs.log" SHIM_LOG="$T/shim.log" SHIM_SEEN="$T/shim-seen.log"
export SHIM_FAIL="" SHIM_CODE=1 SHIM_OUT="" SHIM_SKIP=0 SHIM_MAX=999
export SHIM_GATE="" SHIM_HOLD1="" SHIM_HOLD2=""

# The Git shim answers calls whose arguments start with the glob $SHIM_FAIL:
# it lets the first $SHIM_SKIP through, then prints $SHIM_OUT and exits
# $SHIM_CODE for the next $SHIM_MAX. It holds the first call that starts with
# $SHIM_HOLD1 or $SHIM_HOLD2 until the test opens that gate (see spawn). Every
# other call goes to the real git. Only with_shim and spawn put it on PATH.
cat > "$T/shim/git" <<EOF
#!/usr/bin/env bash
case "\$*" in
  \${SHIM_FAIL:-no call}*)
    echo "\$*" >> "\$SHIM_SEEN"
    n="\$(wc -l < "\$SHIM_SEEN")"
    if [ "\$n" -gt "\$SHIM_SKIP" ] && [ "\$n" -le "\$((SHIM_SKIP + SHIM_MAX))" ]; then
      echo "\$*" >> "\$SHIM_LOG"
      [ -z "\$SHIM_OUT" ] || echo "\$SHIM_OUT"
      exit "\$SHIM_CODE"
    fi ;;
esac
hold() {
  [ -n "\$2" ] || return 0
  case "\$3" in \$2*) ;; *) return 0 ;; esac
  mkdir "\$SHIM_GATE/\$1.ready" 2>/dev/null || return 0
  echo "\$\$" > "\$SHIM_GATE/\$1.ready/pid"
  i=0
  while [ ! -f "\$SHIM_GATE/\$1.go" ]; do
    [ "\$i" -lt 1200 ] || exit 99
    i=\$((i + 1)); sleep 0.05
  done
}
hold 1 "\$SHIM_HOLD1" "\$*"
hold 2 "\$SHIM_HOLD2" "\$*"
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
  printf '%s\n' Vault/Memory/.update-check-state Vault/Memory/update-check-errors.md > "$s/vault/.gitignore"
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
# SEED_DIR picks another seed to copy.
fixture() {
  cp -R "${SEED_DIR:-$T/seed}" "$T/$1" || setup_failed "$1"
  V="$T/$1/vault"; UP="$T/$1/up"; STATE="$V/Vault/Memory/.update-check-state"
  ERRLOG="$V/Vault/Memory/update-check-errors.md"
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
# One key=value line each; the state file and error log are asserted separately.
snapshot() {
  echo "main=$(vg rev-parse main)"
  echo "local=$(vg rev-parse local/main)"
  echo "head=$(vg rev-parse HEAD)"
  echo "branch=$(vg symbolic-ref --short -q HEAD || echo detached)"
  echo "index=$(vg ls-files -s | git hash-object --stdin)"
  echo "files=$(cd "$V" && find . -name .git -prune -o -type f ! -name .update-check-state ! -name update-check-errors.md -exec cksum {} + | sort | git hash-object --stdin)"
  echo "progress=$(in_progress)"
}

LOCK=refs/vault/update-lock
lock_id() { vg rev-parse -q --verify "$LOCK" 2>/dev/null; }
ago() { echo $(( $(date +%s) - $1 )); }
# plant_lock <pid> <epoch>: put a lock in place; sets PLANTED to its ID.
plant_lock() {
  PLANTED="$(printf 'token=planted\npid=%s\nepoch=%s\n' "$1" "$2" | vg hash-object -w --stdin)" \
    && vg update-ref "$LOCK" "$PLANTED" || setup_failed "plant lock"
}
# A PID that has ended.
: & DEAD=$!
wait "$DEAD"

# spawn <name> <glob 1> <glob 2> <script> [args]: start update.sh or the hook in
# the background. The shim holds its first git call that starts with each glob
# until open_gate; it gives up after a minute. Sets GATE and BG.
spawn() {
  local one="$2" two="$3"
  GATE="$T/gate-$(printf '%s' "$1" | tr -c 'A-Za-z0-9' -)"; shift 3
  require_isolated
  mkdir "$GATE" || setup_failed "gate $GATE"
  # Job control, because a plain background job starts with INT ignored.
  set -m
  (
    cd "$V" || exit 99
    export CLAUDE_PROJECT_DIR="$V" PATH="$T/shim:$PATH" SHIM_GATE="$GATE" SHIM_HOLD1="$one" SHIM_HOLD2="$two"
    exec "$BASH" "$@"
  ) > "$GATE/out" 2>&1 </dev/null &
  BG=$!
  set +m
}
use_run() { GATE="$1"; BG="$2"; }
# await <1|2>: wait until the run is held there; fails if it ends first.
await() {
  local i=0
  while [ ! -d "$GATE/$1.ready" ]; do
    kill -0 "$BG" 2>/dev/null && [ "$i" -lt 1200 ] || return 1
    i=$((i + 1)); sleep 0.05
  done
}
open_gate() { : > "$GATE/$1.go"; }
finish() { BG_CODE=0; wait "$BG" || BG_CODE=$?; }

RUN_PATH="$PATH"
OUT=""; CODE=0; BEFORE=""; AFTER=""; STUBS=""; CODES=""; LEAKS=""
# start <script> [args]: run update.sh or the hook. Records in LEAKS any run,
# other than one that found the lock held, that left a lock behind.
start() {
  require_isolated
  : > "$STUB_LOG"; : > "$SHIM_LOG"; : > "$SHIM_SEEN"
  BEFORE="$(snapshot)"
  OUT=$(cd "$V" && CLAUDE_PROJECT_DIR="$V" PATH="$RUN_PATH" "$BASH" "$@" 2>&1 </dev/null); CODE=$?
  AFTER="$(snapshot)"
  STUBS="$(tr '\n' ';' < "$STUB_LOG")"
  CODES="$CODES $CODE"
  [ "$CODE" -eq 11 ] || [ -z "$(lock_id)" ] || LEAKS="$LEAKS ${V#"$T"/}:$CODE"
}
run() { start Vault/Scripts/update.sh "$@"; }
hook() { start "$HOOK"; }
with_shim() {
  SHIM_FAIL="$1"; shift
  RUN_PATH="$T/shim:$PATH"
  "$@"
  RUN_PATH="$PATH"; SHIM_FAIL=""
}
# run_shim <git arguments to fail> [args] and hook_shim <git arguments to fail>:
# one run with the Git shim on PATH. Prefix SHIM_CODE, SHIM_OUT or SHIM_SKIP to
# change how the matched call fails.
run_shim() { local f="$1"; shift; with_shim "$f" run "$@"; }
hook_shim() { with_shim "$1" hook; }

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
# The daily stamp: the fetch succeeded, so the file holds exactly two keys.
stamped() {
  [ "$(state_keys)" = "last_check last_seen_origin " ] \
    && [ "$(state_key last_seen_origin)" = "$(vg rev-parse origin/main)" ] \
    && [ "$(state_key last_check)" -gt 0 ]
}
OLD_STATE="last_check=1
last_seen_origin=1111111111111111111111111111111111111111
retry_after=3600"
old_state() { printf '%s\n' "$OLD_STATE" > "$STATE"; }
state_kept() { [ "$(cat "$STATE")" = "$OLD_STATE" ]; }
# retrying [origin]: the check failed, so the file keeps the previous origin
# (old_state's unless given) with a one-hour retry.
retrying() {
  [ "$(state_keys)" = "last_check last_seen_origin retry_after " ] \
    && [ "$(state_key last_seen_origin)" = "${1-1111111111111111111111111111111111111111}" ] \
    && [ "$(state_key retry_after)" = 3600 ] && [ "$(state_key last_check)" -gt 1 ]
}
# age_state <seconds>: move last_check back that far; sets AGED to it.
age_state() {
  AGED=$(( $(date +%s) - $1 ))
  { echo "last_check=$AGED"; grep -v '^last_check=' "$STATE"; } > "$STATE.tmp" && mv "$STATE.tmp" "$STATE"
}
# notified <text>: the hook printed valid context JSON containing the text.
notified() {
  case "$(printf '%s' "$OUT" | jq -r .hookSpecificOutput.additionalContext 2>/dev/null)" in *"$1"*) return 0 ;; *) return 1 ;; esac
}
logged() { grep -qF -- "$1" "$ERRLOG" 2>/dev/null; }
shim_hits() { wc -l < "$SHIM_LOG" | tr -d ' '; }
# local/main is main plus the given number of replayed personal commits.
replayed() { [ "$(vg merge-base main local/main)" = "$(now main)" ] && [ "$(vg rev-list --count main..local/main)" = "$1" ]; }

ALL_STUBS="git-dfs-guard.sh;migrate-notes-to-inbox.sh --hook;migrate-to-workspace.sh --hook;"
DFS_STUB="git-dfs-guard.sh;"

# inspection_failed <label> <command named in the diagnostic>
inspection_failed() {
  local want="$2"
  check "$1: exit 1, command named" '[ "$CODE" -eq 1 ] && says "$want" && says "No branch was moved."'
  check "$1: main, local/main, HEAD and files unchanged" 'unchanged'
  check "$1: previous origin kept, one-hour retry" 'retrying'
}

# rewrite_upstream <file>: replace the last template commit with another.
rewrite_upstream() {
  git -C "$UP" reset -q --hard HEAD~1
  commit_in "$UP" "$1" rewritten
  git -C "$UP" push -qf origin main || setup_failed "force push"
}

# hook_failed <label> <text in both the log and the notification>
hook_failed() {
  local want="$2"
  check "$1: exit 0, notified" '[ "$CODE" -eq 0 ] && notified "$want"'
  check "$1: logged" 'logged "$want"'
  check "$1: previous origin kept, one-hour retry" 'retrying'
  check "$1: nothing moved" 'unchanged'
}

# won <label>: the background run finished the update and released its lock.
won() {
  AFTER="$(snapshot)"
  check "$1: exit 0, both branches updated" '[ "$BG_CODE" -eq 0 ] && [ "$(now main)" = "$TIP" ] && replayed 1 && [ "$(now progress)" = none ]'
  check "$1: lock released" '[ -z "$(lock_id)" ]'
}

MUTATION="update-ref -m"
UPDATER_FETCH="-c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 fetch origin"
TAKE="update-ref refs/vault/update-lock"
UPDATER=Vault/Scripts/update.sh

# Four parts run side by side, because validate.sh stops a test after 120 s.
# Parts 1, 2 and 4 run in the background with their own logs. Part 3 sends
# signals, so it runs in the foreground: background jobs start with INT ignored.
own_logs() { STUB_LOG="$T/$1-stubs.log"; SHIM_LOG="$T/$1-shim.log"; SHIM_SEEN="$T/$1-shim-seen.log"; }

( # Part 1: exit paths and the session-start hook
own_logs paths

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
check "dirty untracked file, unattended: nothing moved, daily stamp" 'unchanged && stamped'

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
check "fetch failure: nothing moved, one-hour retry with no previous origin" 'unchanged && retrying ""'
check "fetch failure: only the guard called" '[ "$STUBS" = "$DFS_STUB" ]'
old_state
run --unattended
check "fetch failure, unattended: exit 6, nothing moved" '[ "$CODE" -eq 6 ] && unchanged'
check "fetch failure, unattended: previous origin kept, one-hour retry" 'retrying'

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
  check "unattended on $where: nothing moved, only the guard called, daily stamp" 'unchanged && [ "$STUBS" = "$DFS_STUB" ] && stamped'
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

fixture rebase-fails-unattended
upstream template.md two
run_shim "rebase main" --unattended
check "unattended rebase startup fails: exit 8, rolled back as before" '[ "$(shim_hits)" = 1 ] && [ "$CODE" -eq 8 ] && says "Rebase could not start" && unchanged'

# --- Exit 1, manual: git could not start the checkout or the rebase ---
# Both start on topic, so the final branch shows whether the checkout ran.
# startup_failed <label> <command named in the diagnostic> <branch HEAD ends on>
startup_failed() {
  local want="$2" head="$3"
  check "$1: exit 1, command named" '[ "$CODE" -eq 1 ] && says "$want"'
  check "$1: says which branch moved and how to finish" 'says "main has the new template" && says "local/main is unchanged" && says "re-run /update"'
  check "$1: no conflict, continue, abort, rollback or nothing-moved claim" '! printf "%s\n" "$OUT" | grep -qiE "conflict|continue|abort|roll|no branch was moved|nothing"'
  check "$1: main at the fetched template tip" '[ "$(now main)" = "$TIP" ] && [ "$(vg rev-parse origin/main)" = "$TIP" ] && [ "$(was main)" != "$TIP" ]'
  check "$1: local/main tip and files unchanged" '[ "$(now local)" = "$(was local)" ] && [ "$(now files)" = "$(was files)" ]'
  check "$1: HEAD on $3, no rebase in progress" '[ "$(now branch)" = "$head" ] && [ "$(now progress)" = none ]'
  check "$1: only the guard called, one-hour retry" '[ "$STUBS" = "$DFS_STUB" ] && retrying ""'
}
# startup_retried <label>
startup_retried() {
  check "$1, retry: finishes the pending update, exit 0" '[ "$CODE" -eq 0 ] && says "Finishing an earlier update" && replayed 1 && [ "$(now main)" = "$TIP" ]'
  check "$1, retry: on local/main, nothing in progress" '[ "$(now branch)" = local/main ] && [ "$(now progress)" = none ]'
}

fixture rebase-fails-manual
upstream template.md two
vg checkout -q -b topic
run_shim "rebase main"
check "manual rebase startup fails: reached git rebase main" '[ "$(shim_hits)" = 1 ]'
startup_failed "manual rebase startup fails" "git rebase main" local/main
run
startup_retried "manual rebase startup fails"

fixture checkout-blocked
upstream template.md two
vg checkout -q -b topic
: > "$V/.git/index.lock"
run
startup_failed "manual checkout blocked" "git checkout local/main" topic
rm -f "$V/.git/index.lock"
run
startup_retried "manual checkout blocked"

# --- Exit 1: a failed Git inspection moves nothing and is retried in an hour ---
# lose_origin_main <fixture>: the next fetch succeeds but leaves no origin/main.
lose_origin_main() {
  git -C "$T/$1/origin.git" branch -m main trunk && vg update-ref -d refs/remotes/origin/main \
    || setup_failed "lose origin/main in $1"
}

for mode in manual unattended; do
  fixture "no-origin-main-$mode"
  lose_origin_main "no-origin-main-$mode"
  old_state
  if [ "$mode" = unattended ]; then run --unattended; else run; fi
  check "no origin/main $mode: the fetch itself succeeded" 'vg rev-parse -q --verify origin/trunk >/dev/null'
  inspection_failed "no origin/main $mode" "git rev-parse"
done

# ahead_fixture <name>: on main, would realign, then fast-forward and rebase.
ahead_fixture() {
  fixture "$1"
  vg branch -f main local/main
  upstream template.md two
  vg checkout -q main
}
# graph | label | matching calls let through | exit code | output | failing call | command named
while IFS='|' read -r graph label skip code out call named; do
  label="$graph, $label"
  if [ "$graph" = ahead ]; then ahead_fixture "$label"; else fixture "$label"; upstream template.md two; fi
  old_state
  SHIM_SKIP="$skip" SHIM_CODE="$code" SHIM_OUT="$out" run_shim "$call"
  check "$label: shim hit once" '[ "$(shim_hits)" = 1 ]'
  inspection_failed "$label" "$named"
done <<'EOF'
behind|origin commit empty|0|0||rev-parse*origin/main|git rev-parse
behind|ahead count fails|0|128||rev-list --count *..main|git rev-list
behind|ahead count empty|0|0||rev-list --count *..main|git rev-list
behind|ahead count malformed|0|0|1x|rev-list --count *..main|git rev-list
behind|behind count fails|0|128||rev-list --count *..[0-9a-f]|git rev-list
behind|behind count fails after printing 0|0|128|0|rev-list --count *..[0-9a-f]|git rev-list
behind|behind count empty|0|0||rev-list --count *..[0-9a-f]|git rev-list
behind|behind count malformed|0|0|1x|rev-list --count *..[0-9a-f]|git rev-list
behind|ancestry status 128|0|128||merge-base --is-ancestor|git merge-base --is-ancestor
behind|rollback tip fails|0|128||rev-parse main|git rev-parse
ahead|ahead count fails|0|128||rev-list --count *..main|git rev-list
ahead|reflog fails|0|128||reflog|git reflog
ahead|rewrite comparison fails|0|128||rev-list -1 --stdin|git rev-list
ahead|ancestry status 128|0|128||merge-base --is-ancestor|git merge-base --is-ancestor
ahead|merge base fails|0|128||merge-base main [0-9a-f]|git merge-base
ahead|late behind count fails|0|128||rev-list --count *..[0-9a-f]|git rev-list
ahead|late behind count malformed|0|0|1x|rev-list --count *..[0-9a-f]|git rev-list
ahead|late ancestry status 128|1|128||merge-base --is-ancestor|git merge-base --is-ancestor
EOF

fixture same-ancestry
old_state
SHIM_CODE=128 run_shim "merge-base --is-ancestor"
inspection_failed "unchanged, ancestry status 128" "git merge-base --is-ancestor"

# main already holds a template commit that local/main was not rebased onto.
fixture pending
upstream template.md two
vg fetch -q origin && vg branch -qf main origin/main
old_state
SHIM_CODE=128 run_shim "merge-base [!-]* local/main"
check "pending, merge base fails: shim hit once" '[ "$(shim_hits)" = 1 ]'
inspection_failed "pending, merge base fails" "git merge-base"
run
check "pending, ancestry status 1: finished, exit 0" '[ "$CODE" -eq 0 ] && says "Finishing an earlier update" && replayed 1'

# --- An absent origin/main reflog is empty, not failed: the run continues ---
drop_reflog() { rm -f "$V/.git/logs/refs/remotes/origin/main"; }

fixture no-reflog
vg branch -f main local/main
drop_reflog
REFLOG="$(vg reflog show --format='^%H' origin/main 2>&1)"; REFLOG_RC=$?
check "absent reflog: git returns status 0 and no output" '[ "$REFLOG_RC" -eq 0 ] && [ -z "$REFLOG" ]'
run
check "absent reflog: still realigns, exit 9" '[ "$CODE" -eq 9 ] && says "Realigned main with the template" && [ "$(now main)" = "$(vg rev-parse origin/main)" ]'

# Pins today's outcome, not a wanted one: without a reflog the rewrite is not
# seen, and the dropped template commit stays on local/main as a personal one.
fixture no-reflog-rewritten
rewrite_upstream other.md
vg fetch -q origin
drop_reflog
run
check "absent reflog, upstream rewrite: goes unseen, exit 0" '[ "$CODE" -eq 0 ] && says "Realigned main with the template" && ! says "was rewritten"'
check "absent reflog, upstream rewrite: dropped template commit kept on local/main" 'replayed 2'

fixture unrelated
git -C "$UP" checkout -q --orphan fresh && git -C "$UP" commit -qm fresh \
  && git -C "$UP" push -qf origin fresh:main || setup_failed "orphan push"
vg fetch -q origin
drop_reflog
old_state
run
check "no shared history: exit 1, reported" '[ "$CODE" -eq 1 ] && says "share no history"'
check "no shared history: nothing moved, one-hour retry" 'unchanged && retrying'

# --- The session-start hook ---
fixture hook-same
old_state
hook
check "hook, nothing to pull: exit 0, silent, one scan" '[ "$CODE" -eq 0 ] && [ -z "$OUT" ] && [ "$STUBS" = "$DFS_STUB" ]'
check "hook, nothing to pull: daily stamp" 'stamped'

fixture hook-update
upstream template.md two
old_state
hook
check "hook, update: exit 0, notified" '[ "$CODE" -eq 0 ] && notified "Template updated automatically."'
check "hook, update: applied, daily stamp" '[ "$(now main)" = "$TIP" ] && replayed 1 && stamped'

# Exit 7 is a successful inspection, so it keeps the daily window.
fixture hook-rewritten
rewrite_upstream template.md
old_state
hook
check "hook, exit 7 (rewrite): exit 0, notified" '[ "$CODE" -eq 0 ] && notified "update.sh result (exit 7)" && notified "was rewritten"'
check "hook, exit 7 (rewrite): nothing moved, daily stamp" 'unchanged && stamped'

fixture hook-diverged
vg checkout -q main
commit_in "$V" main-only.md stray
vg checkout -q local/main
old_state
hook
check "hook, exit 7 (main not on local/main): exit 0, notified" '[ "$CODE" -eq 0 ] && notified "update.sh result (exit 7)" && notified "not on local/main"'
check "hook, exit 7 (main not on local/main): nothing moved, daily stamp" 'unchanged && stamped'

# The inspection fails. A second scan would show up as a second guard call.
fixture hook-no-origin-main
lose_origin_main hook-no-origin-main
old_state
hook
hook_failed "hook, no origin/main" "git rev-parse"
check "hook, no origin/main: one scan" '[ "$STUBS" = "$DFS_STUB" ]'
age_state 1800
hook
check "hook, no origin/main, 30 min later: throttled" '[ "$CODE" -eq 0 ] && [ -z "$OUT$STUBS" ] && [ "$(state_key last_check)" = "$AGED" ]'
age_state 7200
hook
check "hook, no origin/main, 2 h later: checks again, still retrying" '[ "$CODE" -eq 0 ] && [ "$(state_key last_check)" != "$AGED" ] && retrying'
git -C "$T/hook-no-origin-main/origin.git" branch -m trunk main
age_state 7200
hook
check "hook, origin/main back, 2 h later: daily stamp, silent" '[ "$CODE" -eq 0 ] && [ -z "$OUT" ] && stamped'

while IFS='|' read -r label code out call named; do
  fixture "hook-$label"
  upstream template.md two
  old_state
  SHIM_CODE="$code" SHIM_OUT="$out" hook_shim "$call"
  hook_failed "hook, $label" "$named"
  check "hook, $label: one scan" '[ "$(shim_hits)" = 1 ] && [ "$STUBS" = "$DFS_STUB" ]'
done <<'EOF'
origin commit empty|0||rev-parse*origin/main|git rev-parse
behind count fails|128||rev-list --count *..[0-9a-f]|git rev-list
behind count fails after printing 0|128|0|rev-list --count *..[0-9a-f]|git rev-list
behind count empty|0||rev-list --count *..[0-9a-f]|git rev-list
behind count malformed|0|1x|rev-list --count *..[0-9a-f]|git rev-list
ancestry status 128|128||merge-base --is-ancestor|git merge-base --is-ancestor
EOF

fixture hook-updater-inspection
upstream template.md two
old_state
SHIM_CODE=128 hook_shim "rev-list --count *..main"
hook_failed "hook, updater inspection fails" "exit 1"
check "hook, updater inspection fails: diagnostic passed on" 'notified "No branch was moved."'

# Here the inspection has succeeded, so only the exit code keeps the retry.
fixture hook-updater-realign
vg branch -f main local/main
upstream template.md two
old_state
hook_shim "branch -f main"
hook_failed "hook, updater realign fails" "exit 1"

fixture hook-updater-fetch
upstream template.md two
old_state
hook_shim "-c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 fetch origin"
check "hook, updater fetch fails: exit 0, silent" '[ "$CODE" -eq 0 ] && [ -z "$OUT" ] && [ "$(shim_hits)" = 1 ]'
check "hook, updater fetch fails: logged" 'logged "exit 6"'
check "hook, updater fetch fails: previous origin kept, one-hour retry" 'retrying'
check "hook, updater fetch fails: nothing moved" 'unchanged'

fixture hook-no-updater
vg rm -q Vault/Scripts/update.sh && vg commit -qm "no updater" || setup_failed "remove update.sh"
lose_origin_main hook-no-updater
old_state
hook
hook_failed "hook, no updater, no origin/main" "git rev-parse"

# --- Every exit path releases the lock ---
check "every run so far released its lock" '[ -z "$LEAKS" ]'
fixture no-local-main
vg branch -m local/main other
run 2>/dev/null
check "no local/main: exit 3, lock released" '[ "$CODE" -eq 3 ] && unchanged && [ -z "$LEAKS" ]'
for code in 0 1 3 4 5 6 7 8 9 10; do
  check "exit $code was among the runs that released their lock" 'case "$CODES " in *" $code "*) true ;; *) false ;; esac'
done

fixture no-git-dir
SHIM_CODE=128 run_shim "rev-parse --git-dir"
check "no git dir: exit 1, no lock, no cleanup noise" '[ "$CODE" -eq 1 ] && [ "$OUT" = "Could not resolve .git directory." ] && [ -z "$(lock_id)" ]'
check "outside a repository: fixture is not one" '! (cd "$T/home" && git rev-parse --git-dir) >/dev/null 2>&1'
OUT="$(cd "$T/home" && "$BASH" "$T/seed/vault/Vault/Scripts/update.sh" 2>&1)"; CODE=$?
check "outside a repository: exit 2, no cleanup noise" '[ "$CODE" -eq 2 ] && [ "$OUT" = "Not a git repository — /update cannot run." ]'

echo "$passes $failures" > "$T/paths.tally"
) > "$T/paths.out" 2>&1 &
PATHS=$!; PARTS="$PATHS"

( # Part 2: the outcome map
own_logs outcomes

# --- One scan, one fetch, one state file ---
# counted <run or hook> [args]: the shim notes every fetch and fails none.
counted() { SHIM_SKIP=999 with_shim "*fetch" "$@"; }
# Local "git fetch ." calls do not count.
remote_fetches() { grep -v 'fetch [.] ' "$SHIM_SEEN" | grep -c fetch; }
scans() { grep -c git-dfs-guard "$STUB_LOG"; }
# The hook skipped the check: old_state's origin, 24 h window.
skipped() {
  [ "$(state_keys)" = "last_check last_seen_origin " ] \
    && [ "$(state_key last_seen_origin)" = 1111111111111111111111111111111111111111 ] && [ "$(state_key last_check)" -gt 1 ]
}
silent() { [ "$CODE" -eq 0 ] && [ -z "$OUT" ]; }

main_ahead() { vg branch -qf main local/main || setup_failed "main ahead"; }
leave_local_main() { vg checkout -q -b topic || setup_failed topic; }
set_up() {
  case "$1" in *update*|*dirty-pending*|*off-pending*|*ahead-pending*) upstream template.md two ;; esac
  case "$1" in *ahead*) main_ahead ;; esac
  case "$1" in *off*) leave_local_main ;; esac
  case "$1" in *dirty*) echo new > "$V/untracked.md" ;; esac
  case "$1" in
    rewritten) rewrite_upstream template.md ;;
    diverged) vg checkout -q main; commit_in "$V" main-only.md stray; vg checkout -q local/main ;;
    conflict) commit_in "$V" shared.md local; upstream shared.md template ;;
    unreachable) vg remote set-url origin "$T/$2/missing.git" ;;
  esac
}
# The outcome map. Each row runs update.sh --unattended, then the hook, in two
# fixtures set up the same way: exit code, notification, state file, movement.
while IFS='|' read -r name code told state moves; do
  for via in updater hook; do
    fixture "map-$name-$via"
    set_up "$name" "map-$name-$via"
    old_state
    label="map, $name, $via"
    if [ "$via" = updater ]; then
      counted run --unattended
      check "$label: exit $code" '[ "$CODE" -eq "$code" ]'
    else
      counted hook
      case "$told" in
        notify) check "$label: notified with exit $code" '[ "$CODE" -eq 0 ] && notified "update.sh result (exit $code)"' ;;
        log)    check "$label: silent, logged" 'silent && logged "exit $code"' ;;
        silent) check "$label: silent, nothing logged" 'silent && [ ! -e "$ERRLOG" ]' ;;
      esac
    fi
    check "$label: $state state" '"$state"'
    check "$label: one DFS scan" '[ "$(scans)" = 1 ]'
    check "$label: one remote fetch" '[ "$(remote_fetches)" = 1 ]'
    case "$moves" in
      still)   check "$label: no ref, HEAD or file moved" 'unchanged' ;;
      updated) check "$label: updated" '[ "$(now main)" = "$TIP" ] && replayed 1' ;;
      realign) check "$label: main realigned, nothing else moved" '[ "$(now main)" = "$(vg rev-parse origin/main)" ] && [ "$(was main)" != "$(now main)" ] && [ "$(now local)" = "$(was local)" ] && [ "$(now head)" = "$(was head)" ] && [ "$(now files)" = "$(was files)" ]' ;;
    esac
  done
done <<'EOF'
update|0|notify|stamped|updated
ahead-pending|0|notify|stamped|updated
quiet|9|silent|stamped|still
quiet-dirty|9|silent|stamped|still
quiet-off|9|silent|stamped|still
quiet-off-dirty|9|silent|stamped|still
ahead|9|silent|stamped|realign
dirty-pending|5|notify|stamped|still
dirty-ahead|5|notify|stamped|still
off-pending|10|notify|stamped|still
off-ahead|10|notify|stamped|still
off-ahead-pending|10|notify|stamped|still
rewritten|7|notify|stamped|still
diverged|7|notify|stamped|still
conflict|8|notify|stamped|still
unreachable|6|log|retrying|still
EOF

# A failed fetch keeps its one-hour retry.
age_state 1800
hook
check "hook, fetch failed 30 min ago: throttled" 'silent && [ -z "$STUBS" ] && [ "$(state_key last_check)" = "$AGED" ]'
age_state 7200
hook
check "hook, fetch failed 2 h ago: tries again" 'silent && [ "$STUBS" = "$DFS_STUB" ] && [ "$(state_key last_check)" != "$AGED" ] && retrying'

# Exit 1 rows that the inspection table above does not have.
for mode in manual unattended; do
  arg=""; [ "$mode" = manual ] || arg=--unattended
  fixture "status-fails-$mode"
  upstream template.md two
  old_state
  SHIM_CODE=128 run_shim "status --porcelain" $arg
  inspection_failed "git status fails, $mode" "git status"

  fixture "realign-fails-$mode"
  main_ahead
  old_state
  run_shim "branch -f main" $arg
  check "realign fails, $mode: exit 1, nothing moved, one-hour retry" '[ "$CODE" -eq 1 ] && says "could not realign main" && unchanged && retrying'

  fixture "fast-forward-fails-$mode"
  upstream template.md two
  old_state
  run_shim "update-ref -m" $arg
  check "fast-forward fails, $mode: exit 7, nothing moved, daily stamp" '[ "$CODE" -eq 7 ] && says "Could not fast-forward main" && unchanged && stamped'

  fixture "pre-stamp-$mode"
  upstream template.md two
  old_state
  spawn "pre-stamp-$mode" "$UPDATER_FETCH" "" "$UPDATER" $arg
  check "$mode: one-hour retry in place before the fetch" 'await 1 && retrying'
  open_gate 1
  finish
  won "$mode, after the pre-stamp"
  check "$mode, after the pre-stamp: daily stamp" 'stamped'

  # Moving this main would leave the other worktree's files behind.
  fixture "main-in-worktree-$mode"
  upstream template.md two
  vg worktree add -q "$T/main-in-worktree-$mode/linked" main || setup_failed worktree
  run $arg
  check "main checked out in another worktree, $mode: exit 7, nothing moved" '[ "$CODE" -eq 7 ] && says "Could not fast-forward main" && unchanged && stamped'
  check "main checked out in another worktree, $mode: that worktree is still clean" '[ -z "$(git -C "$T/main-in-worktree-$mode/linked" status --porcelain)" ]'
done
fixture status-fails-hook
upstream template.md two
old_state
SHIM_CODE=128 hook_shim "status --porcelain"
hook_failed "hook, git status fails" "git status"

# Manual runs: the stamps the checks further up do not cover.
fixture manual-dirty
upstream template.md two
echo edited > "$V/shared.md"
old_state
counted run
check "manual, dirty: exit 5 before any fetch, state file as it was" '[ "$CODE" -eq 5 ] && [ "$(remote_fetches)" = 0 ] && state_kept'
fixture manual-unreachable
vg remote set-url origin "$T/manual-unreachable/missing.git"
old_state
run
check "manual, fetch failed: exit 6, one-hour retry" '[ "$CODE" -eq 6 ] && retrying'
fixture manual-realign-checkout
main_ahead
vg checkout -q main
: > "$V/.git/index.lock"
old_state
run
check "manual, checkout before realigning fails: exit 1, nothing moved, one-hour retry" '[ "$CODE" -eq 1 ] && says "could not check out local/main" && unchanged && retrying'
for arg in "" --unattended; do
  fixture "mid-rebase-state$arg"
  commit_in "$V" shared.md local; upstream shared.md template
  vg fetch -q origin; vg rebase origin/main >/dev/null 2>&1
  old_state
  run $arg
  check "mid-rebase${arg:+, unattended}: exit 4, state file as it was" '[ "$CODE" -eq 4 ] && state_kept'
done

# origin/main moves once update.sh has resolved it. The verified commit is then
# on no ref at all, and is still the one applied.
while IFS='|' read -r where arg graph; do
  label="tracking ref moves, ${arg:-manual} on $where, main $graph"
  fixture "moved-$where$arg-$graph"
  upstream template.md two
  [ "$graph" = behind ] || main_ahead
  case "$where" in main) vg checkout -q main ;; topic) leave_local_main ;; esac
  spawn "$label" "rev-list --count *..main" "" "$UPDATER" $arg
  check "$label: held after the fetch" 'await 1 && [ "$(vg rev-parse origin/main)" = "$TIP" ]'
  OTHER="$(vg commit-tree -p "origin/main~1" -m other "origin/main~1^{tree}")" \
    && vg update-ref refs/remotes/origin/main "$OTHER" || setup_failed "move origin/main"
  check "$label: verified commit is on no ref" '[ -z "$(vg for-each-ref --contains "$TIP")" ]'
  open_gate 1
  finish
  won "$label"
  check "$label: files match, clean, on local/main" '[ "$(cat "$V/template.md")" = two ] && [ -z "$(vg status --porcelain)" ] && [ "$(now branch)" = local/main ]'
  check "$label: state file names the verified commit" '[ "$(state_key last_seen_origin)" = "$TIP" ] && [ "$(state_keys)" = "last_check last_seen_origin " ]'
done <<'EOF'
local|--unattended|behind
local|--unattended|ahead
topic||behind
main||behind
main||ahead
EOF

# Someone commits to main between the inspection and the fast-forward.
fixture main-moves
upstream template.md two
spawn main-moves "update-ref -m" "" "$UPDATER" --unattended
check "main moves before the fast-forward: held" 'await 1'
OTHER="$(vg commit-tree -p main -m other "main^{tree}")" && vg update-ref refs/heads/main "$OTHER" || setup_failed "move main"
open_gate 1
finish
check "main moves before the fast-forward: exit 7, the new commit is kept" '[ "$BG_CODE" -eq 7 ] && [ "$(vg rev-parse main)" = "$OTHER" ]'

# --- The hook and update.sh's exit codes ---
# The hook skips, so it never calls update.sh. Two of these have no repository
# or no origin for the isolation guard to read, so they only check the folder.
for why in maintainer no-repository no-local-main mid-rebase no-origin; do
  fixture "skip-$why"
  commit_in "$V" shared.md local; upstream shared.md template
  case "$why" in
    no-repository) rm -rf "$V/.git" ;;
    no-local-main) vg branch -m local/main other ;;
    mid-rebase) vg fetch -q origin; vg rebase origin/main >/dev/null 2>&1 ;;
    no-origin) vg remote remove origin ;;
  esac
  old_state
  under_t "$V" || { echo "ISOLATION FAILED: $V"; exit 1; }
  : > "$STUB_LOG"; : > "$SHIM_SEEN"
  [ "$why" != maintainer ] || export CLAUDE_TEMPLATE_MAINTAINER=1
  OUT=$(cd "$V" && SHIM_FAIL="*fetch" SHIM_SKIP=999 CLAUDE_PROJECT_DIR="$V" PATH="$T/shim:$PATH" "$BASH" "$HOOK" 2>&1 </dev/null); CODE=$?
  unset CLAUDE_TEMPLATE_MAINTAINER
  check "hook skips, $why: silent, no scan, no fetch" 'silent && [ "$(scans)" = 0 ] && [ "$(remote_fetches)" = 0 ]'
  check "hook skips, $why: previous origin, 24 h" 'skipped'
done

# The vault changes between the hook's checks and update.sh's own: a skip.
while IFS='|' read -r code skip call; do
  fixture "race-exit-$code"
  upstream template.md two
  old_state
  SHIM_CODE=128 SHIM_SKIP="$skip" hook_shim "$call"
  check "hook, update.sh exit $code: silent, logged" 'silent && [ "$(shim_hits)" = 1 ] && logged "update.sh exit $code"'
  check "hook, update.sh exit $code: nothing moved, previous origin, 24 h" 'unchanged && skipped'
done <<'EOF'
2|0|rev-parse --show-toplevel
3|1|rev-parse --verify local/main
EOF

# An update.sh that only prints a line and exits with the given code.
for code in 4 42 126; do
  fixture "fake-exit-$code"
  printf '%s\n' 'echo "partial output"' "exit $code" > "$V/Vault/Scripts/update.sh"
  vg commit -qam "fake update.sh" || setup_failed "fake update.sh"
  old_state
  hook
  if [ "$code" = 4 ]; then
    check "hook, update.sh exit 4: silent, logged, previous origin, 24 h" 'silent && logged "update.sh exit 4" && skipped'
  else
    hook_failed "hook, unlisted exit $code" "exit $code"
    check "hook, unlisted exit $code: says it stopped early, passes its output on" 'notified "stopped before it finished" && notified "partial output"'
  fi
done

fixture hook-killed
upstream template.md two
old_state
spawn hook-killed "$MUTATION" "" "$HOOK"
check "hook, update.sh killed: it holds the lock" 'await 1 && [ -n "$(lock_id)" ]'
kill -s KILL "$(vg cat-file blob "$LOCK" | sed -n 's/^pid=//p')"
open_gate 1
finish
OUT="$(cat "$GATE/out")"
check "hook, update.sh killed: exit 0, notified, logged" '[ "$BG_CODE" -eq 0 ] && notified "exit 137" && notified "stopped before it finished" && logged "exit 137"'
check "hook, update.sh killed: one-hour retry" 'retrying'
plant_lock "$DEAD" "$(ago 3700)"
age_state 3700
hook
check "hook, update.sh killed, an hour later: finishes the update" 'notified "Template updated automatically." && [ "$(now main)" = "$TIP" ] && replayed 1 && stamped'

# Nothing is scanned, fetched or written before the lock is taken.
fixture hook-lock-first
upstream template.md two
old_state
: > "$STUB_LOG"
spawn hook-lock-first "$TAKE" "$UPDATER_FETCH" "$HOOK"
check "hook, before the lock: no scan, no new commits, state file as it was" 'await 1 && [ ! -s "$STUB_LOG" ] && [ "$(vg rev-parse origin/main)" != "$TIP" ] && state_kept'
open_gate 1
check "hook, at the fetch: lock held, scanned once" 'await 2 && [ -n "$(lock_id)" ] && [ "$(scans)" = 1 ]'
open_gate 2
finish
won "hook, lock first"

# Leftover lock files that make a plain git fetch fail.
for what in junk-copy missing-object empty; do
  fixture "hook-lock-$what"
  upstream template.md two
  old_state
  mkdir -p "$V/.git/refs/vault" || setup_failed "lock $what"
  case "$what" in
    junk-copy) vg rev-parse HEAD > "$V/.git/$LOCK 2" ;;
    missing-object) echo 1111111111111111111111111111111111111111 > "$V/.git/$LOCK" ;;
    empty) : > "$V/.git/$LOCK" ;;
  esac
  check "hook, lock $what: a plain git fetch fails" '! vg fetch -q origin 2>/dev/null'
  hook
  if [ "$what" = empty ]; then
    hook_failed "hook, lock empty" "exit 1"
    check "hook, lock empty: says which files to delete" "notified \"delete the files whose names start with 'update-lock'\""
  else
    check "hook, lock $what: updates without a manual run" 'notified "Template updated automatically." && [ "$(now main)" = "$TIP" ] && replayed 1 && stamped && [ -z "$(lock_id)" ]'
  fi
done

# What the DFS guard prints is logged unless it found nothing, and reaches the
# user only with an update result.
ZERO="git-dfs-guard: removed 0 junk refs, 0 twin duplicates"
while IFS='|' read -r name told; do
  for found in nothing twin; do
    fixture "guard-$name-$found"
    set_up "$name"
    printf '%s\n' '#!/usr/bin/env bash' > "$V/Vault/Scripts/git-dfs-guard.sh"
    if [ "$found" = twin ]; then
      echo "echo 'find: refs: Permission denied' >&2; echo 'git-dfs-guard: kept a 2.md'; echo '$ZERO; kept 1 that differ'" >> "$V/Vault/Scripts/git-dfs-guard.sh"
    else
      echo "echo '$ZERO'" >> "$V/Vault/Scripts/git-dfs-guard.sh"
    fi
    vg commit -qam "guard output" || setup_failed "guard output"
    old_state
    hook
    label="guard found $found, $name"
    if [ "$found" = twin ]; then check "$label: logged in full" 'logged "kept a 2.md" && logged "find: refs: Permission denied" && logged "kept 1 that differ"'
    else check "$label: not logged" '! logged git-dfs-guard'; fi
    case "$told" in
      silent)  check "$label: silent" 'silent' ;;
      without) check "$label: notified without the guard lines" 'notified "update.sh result" && ! notified "git-dfs-guard" && ! notified "Permission denied"' ;;
      with)    check "$label: notified with the guard lines" 'notified "update.sh result" && notified "removed 0 junk refs"' ;;
    esac
  done
done <<'EOF'
quiet|silent
off-pending|without
update|with
EOF

check "every run in this part released its lock" '[ -z "$LEAKS" ]'

echo "$passes $failures" > "$T/outcomes.tally"
) > "$T/outcomes.out" 2>&1 &
OUTCOMES=$!; PARTS="$PARTS $OUTCOMES"

( # Part 4: per-clone model choices (plan 242) survive every exit path
own_logs choices

# The real model-choices.sh when there is one, else a stub with its contract:
# apply / unapply (exit 3 on other local edits) / notices <old> <new> (NOTICE
# lines for kept choices whose template default changed).
CHOICES_SCRIPT="${MODEL_CHOICES_SCRIPT:-Vault/Scripts/model-choices.sh}"
if [ -f "$CHOICES_SCRIPT" ]; then
  echo "info  model choices: testing against $CHOICES_SCRIPT"
else
  echo "info  model choices: $CHOICES_SCRIPT absent, testing against a contract stub"
  CHOICES_SCRIPT="$T/model-choices-stub.sh"
  cat > "$CHOICES_SCRIPT" <<'EOF'
#!/usr/bin/env bash
set -u
cd "$(git rev-parse --show-toplevel)" || exit 1
F=Vault/Config/model-choices.local.md
persona() {
  local p
  for p in .claude/agents/*.md; do
    [ "$(sed -n 's/^name: *//p' "$p" | head -1 | tr -d ' ')" = "$1" ] && { echo "$p"; return 0; }
  done
  return 1
}
choices() { sed -n 's/^\([A-Za-z]*\): *\([^ ]*\) *\([^ ]*\)$/\1 \2 \3/p' "$F"; }
strip() { grep -v -e '^model:' -e '^effort:'; }
case "${1:-}" in
  apply)
    [ -f "$F" ] || exit 0
    choices | while read -r tok model effort; do
      p="$(persona "$tok")" || { echo "unknown token $tok"; exit 2; }
      if [ -n "$(git ls-files -u -- "$p")" ]; then echo "warning: $p is in conflict, choice not applied"; continue; fi
      sed -e "s/^model:.*/model: $model/" -e "s/^effort:.*/effort: $effort/" "$p" > "$p.tmp" && mv "$p.tmp" "$p" \
        && git update-index --skip-worktree -- "$p" || exit 1
    done ;;
  unapply)
    files="$(git ls-files -v -- .claude/agents | sed -n 's/^S //p')"
    for p in $files; do
      [ "$(git show ":$p" | strip)" = "$(strip < "$p")" ] || { echo "$p has local edits besides model: and effort:"; exit 3; }
    done
    for p in $files; do
      git update-index --no-skip-worktree -- "$p" && git checkout -- "$p" || exit 1
    done ;;
  notices)
    [ -f "$F" ] || exit 0
    at() { git show "$1:$2" | sed -n -e 's/^model: *//p' -e 's/^effort: *//p' | tr '\n' ' ' | sed 's/ $//'; }
    choices | while read -r tok model effort; do
      p="$(persona "$tok")" || continue
      old="$(at "$2" "$p")" new="$(at "$3" "$p")"
      [ "$old" = "$new" ] || [ "$new" = "$model $effort" ] \
        || echo "NOTICE: template default for $tok changed from $old to $new; you're keeping $model $effort"
    done ;;
  *) exit 1 ;;
esac
EOF
fi

PERSONA=.claude/agents/senior-adviser.md
# persona_text <model> <body line>
persona_text() { printf -- '---\nname: Senior Adviser\nmodel: %s\neffort: high\n---\n%s\n' "$1" "$2"; }

# A second seed: the template ships the persona and model-choices.sh, and this
# clone has chosen another model for it, applied.
C="$T/seed-choices"
cp -R "$T/seed" "$C" || setup_failed seed-choices
vg_c() { git -C "$C/vault" "$@"; }
vg_c remote set-url origin "$C/origin.git" && git -C "$C/up" remote set-url origin "$C/origin.git" \
  && mkdir -p "$C/up/.claude/agents" "$C/up/Vault/Scripts" \
  && persona_text claude-fable-5-2 "body one" > "$C/up/$PERSONA" \
  && cp "$CHOICES_SCRIPT" "$C/up/Vault/Scripts/model-choices.sh" \
  && echo 'Vault/Config/*.local.md' >> "$C/up/.gitignore" \
  && git -C "$C/up" add -A && git -C "$C/up" commit -qm "ship persona and model choices" \
  && git -C "$C/up" push -q origin main \
  && vg_c fetch -q origin && vg_c branch -f main origin/main && vg_c rebase -q main \
  && mkdir -p "$C/vault/Vault/Config" \
  && echo 'SeniorAdviser: claude-opus-5-6 xhigh' > "$C/vault/Vault/Config/model-choices.local.md" \
  && (cd "$C/vault" && bash Vault/Scripts/model-choices.sh apply) \
  || setup_failed seed-choices
fixture_c() { SEED_DIR="$C" fixture "$1"; }

# applied: the working copy carries the choice, git sees nothing, the index
# keeps the template's own pin.
applied() {
  grep -qx 'model: claude-opus-5-6' "$V/$PERSONA" && grep -qx 'effort: xhigh' "$V/$PERSONA" \
    && [ "$(vg ls-files -v -- "$PERSONA" | cut -c1)" = S ] && [ -z "$(vg status --porcelain)" ] \
    && ! vg show ":$PERSONA" | grep -q claude-opus-5-6
}
not_applied() { grep -qx 'model: claude-fable-5-2' "$V/$PERSONA" && [ "$(vg ls-files -v -- "$PERSONA" | cut -c1)" = H ]; }

fixture_c choice-seed
check "choices seed: choice applied before any update" 'applied'

for mode in manual unattended; do
  fixture_c "choice-unrelated-$mode"
  upstream template.md two
  if [ "$mode" = unattended ]; then run --unattended; else run; fi
  check "choice, unrelated upstream change, $mode: exit 0, updated" '[ "$CODE" -eq 0 ] && [ "$(now main)" = "$TIP" ] && replayed 1'
  check "choice, unrelated upstream change, $mode: still applied" 'applied'
  check "choice, unrelated upstream change, $mode: no NOTICE (default unchanged)" '! says NOTICE'
done

fixture_c choice-same-file
persona_text claude-fable-5-2 "body two" > "$UP/$PERSONA"
git -C "$UP" commit -qam "persona body" && git -C "$UP" push -q origin main || setup_failed "persona body"
run
check "choice, upstream persona body change: exit 0" '[ "$CODE" -eq 0 ] && replayed 1'
check "choice, upstream persona body change: new body arrives, choice kept" 'grep -qx "body two" "$V/$PERSONA" && applied'
check "choice, upstream persona body change: no NOTICE (default unchanged)" '! says NOTICE'

fixture_c choice-default-changed
persona_text claude-sonnet-5-6 "body one" > "$UP/$PERSONA"
git -C "$UP" commit -qam "persona default" && git -C "$UP" push -q origin main || setup_failed "persona default"
run
check "choice, template default changed: exit 0, choice kept" '[ "$CODE" -eq 0 ] && applied'
check "choice, template default changed: index holds the new default" 'vg show ":$PERSONA" | grep -qx "model: claude-sonnet-5-6"'
check "choice, template default changed: notice names old and new default and the kept choice" 'says "NOTICE: template default for SeniorAdviser changed from claude-fable-5-2 high to claude-sonnet-5-6 high; you'"'"'re keeping claude-opus-5-6 xhigh"'

for mode in manual unattended; do
  fixture_c "choice-refused-$mode"
  upstream template.md two
  echo "my own line" >> "$V/$PERSONA"
  if [ "$mode" = unattended ]; then run --unattended; else run; fi
  check "unapply refused, $mode: exit 5, persona file named, no branch moved" '[ "$CODE" -eq 5 ] && says "$PERSONA" && says "no branch was moved"'
  check "unapply refused, $mode: nothing moved, edit and choice kept" 'unchanged && grep -qx "my own line" "$V/$PERSONA" && grep -qx "model: claude-opus-5-6" "$V/$PERSONA"'
done

# The steps exit 5 prints must work as printed in an ordinary clone, where the
# real pre-commit hook refuses to commit a persona file. The test runs the
# indented command lines of the message in order.
fixture_c choice-refused-steps
unset CLAUDE_TEMPLATE_MAINTAINER
mkdir -p "$V/.githooks" "$V/.git/info" "$V/Workspace/Inbox" && cp .githooks/pre-commit "$V/.githooks/pre-commit" \
  && chmod +x "$V/.githooks/pre-commit" && printf '%s\n' /.githooks/ /Workspace/ >> "$V/.git/info/exclude" \
  && vg config core.hooksPath .githooks || setup_failed "pre-commit hook"
upstream template.md two
echo "my own line" >> "$V/$PERSONA"
run
STEPS="$(printf '%s\n' "$OUT" | sed -n 's/^  //p' | sed "s|<file>|$PERSONA|g")"
check "exit-5 steps: exit 5 prints commands to run" '[ "$CODE" -eq 5 ] && [ -n "$STEPS" ]'
check "exit-5 steps: only a maintainer is told to commit" '! printf "%s\n" "$OUT" | grep -i commit | grep -qvi maintainer'
check "exit-5 steps: every printed command succeeds" '[ -n "$STEPS" ] && (cd "$V" && printf "%s\n" "set -e" "$STEPS" | bash >/dev/null 2>&1)'
check "exit-5 steps: the edit is saved under Workspace/" 'grep -qx "my own line" "$V/Workspace/Inbox/${PERSONA##*/}"'
run
check "exit-5 steps: /update then succeeds with the choice applied" '[ "$CODE" -eq 0 ] && [ "$(now main)" = "$TIP" ] && replayed 1 && applied && ! grep -qx "my own line" "$V/$PERSONA"'
vg update-index --no-skip-worktree -- "$PERSONA"; echo "my own line" >> "$V/$PERSONA"; vg add "$PERSONA"
check "exit-5 steps: the pre-commit hook was live and refuses the persona" '! vg commit -qm persona >/dev/null 2>&1'

fixture_c choice-up-to-date
run
check "choice, exit 9: nothing moved, still applied" '[ "$CODE" -eq 9 ] && unchanged && applied'

# Exit 8 with the conflict elsewhere: the persona stays on the template while
# the rebase is open, and the next session start re-applies after --continue.
fixture_c choice-conflict-other
commit_in "$V" shared.md local; upstream shared.md template
run
check "choice, exit 8 elsewhere: mid-rebase, persona left on the template" '[ "$CODE" -eq 8 ] && [ "$(now progress)" = rebase ] && not_applied && says "choices not applied"'
echo resolved > "$V/shared.md"
vg add shared.md && vg -c core.editor=: rebase --continue >/dev/null 2>&1
check "choice, exit 8 elsewhere: rebase --continue completes" '[ "$(in_progress)" = none ] && not_applied'
hook
check "choice, exit 8 elsewhere: next session start re-applies" '[ "$CODE" -eq 0 ] && applied'

# Exit 8 elsewhere when the update also changes the persona file: nothing
# applied mid-rebase stops git rebase --abort or --continue from finishing.
for end in abort continue; do
  fixture_c "choice-conflict-persona-changed-$end"
  commit_in "$V" shared.md local
  persona_text claude-fable-5-2 "body two" > "$UP/$PERSONA"
  git -C "$UP" commit -qam "persona body" || setup_failed "persona body"
  upstream shared.md template
  run
  check "choice, exit 8, persona changed upstream, $end: mid-rebase on the template's new persona" '[ "$CODE" -eq 8 ] && [ "$(now progress)" = rebase ] && not_applied && grep -qx "body two" "$V/$PERSONA"'
  hook
  check "choice, exit 8, persona changed upstream, $end: hook mid-rebase applies nothing" '[ "$CODE" -eq 0 ] && not_applied && [ "$(in_progress)" = rebase ]'
  if [ "$end" = abort ]; then
    check "choice, exit 8, persona changed upstream, abort: git rebase --abort succeeds" 'vg rebase --abort >/dev/null 2>&1 && [ "$(in_progress)" = none ] && grep -qx "body one" "$V/$PERSONA"'
    (cd "$V" && bash Vault/Scripts/model-choices.sh apply) >/dev/null 2>&1
    check "choice, exit 8, persona changed upstream, abort: next apply restores the choice" 'applied'
  else
    echo resolved > "$V/shared.md"
    check "choice, exit 8, persona changed upstream, continue: git rebase --continue succeeds" 'vg add shared.md && vg -c core.editor=: rebase --continue >/dev/null 2>&1 && [ "$(in_progress)" = none ] && grep -qx "body two" "$V/$PERSONA"'
    hook
    check "choice, exit 8, persona changed upstream, continue: next session start restores the choice" '[ "$CODE" -eq 0 ] && applied'
  fi
done

# Exit 8 in the persona file itself: apply leaves the conflict alone, and the
# session-start hook re-applies once the rebase is finished by hand.
fixture_c choice-conflict-persona
(cd "$V" && bash Vault/Scripts/model-choices.sh unapply) >/dev/null || setup_failed "unapply for local commit"
persona_text claude-fable-5-2 "body local" > "$V/$PERSONA"
vg commit -qam "local persona body" || setup_failed "local persona body"
(cd "$V" && bash Vault/Scripts/model-choices.sh apply) >/dev/null || setup_failed "re-apply"
persona_text claude-fable-5-2 "body template" > "$UP/$PERSONA"
git -C "$UP" commit -qam "template persona body" && git -C "$UP" push -q origin main || setup_failed "template persona body"
run
check "choice, exit 8 in the persona: exit 8 kept, conflict markers left alone" '[ "$CODE" -eq 8 ] && [ "$(vg diff --name-only --diff-filter=U)" = "$PERSONA" ] && grep -q "^<<<<<<<" "$V/$PERSONA"'
hook
check "choice, exit 8 in the persona: hook mid-rebase leaves the conflict alone" '[ "$CODE" -eq 0 ] && grep -q "^<<<<<<<" "$V/$PERSONA" && [ "$(in_progress)" = rebase ]'
persona_text claude-fable-5-2 "body merged" > "$V/$PERSONA"
vg add "$PERSONA" && vg -c core.editor=: rebase --continue >/dev/null 2>&1
check "choice, exit 8 in the persona: rebase finished by hand, not yet applied" '[ "$(in_progress)" = none ] && not_applied'
hook
check "choice, exit 8 in the persona: next session start re-applies" '[ "$CODE" -eq 0 ] && applied && grep -qx "body merged" "$V/$PERSONA"'

# A run that finds the lock held must not touch the persona: the other run may
# have it un-applied mid-rebase.
fixture_c choice-locked
upstream template.md two
(cd "$V" && bash Vault/Scripts/model-choices.sh unapply) >/dev/null || setup_failed "unapply for lock"
plant_lock "$$" "$(date +%s)"
run
check "choice, lock held: exit 11, persona left un-applied" '[ "$CODE" -eq 11 ] && not_applied'
# The hook exits 0 while the planted lock stays, which start() counts as a leak.
KEPT_LEAKS="$LEAKS"; hook; LEAKS="$KEPT_LEAKS"
check "choice, lock held: session start leaves the persona alone too" '[ "$CODE" -eq 0 ] && not_applied'
vg update-ref -d "$LOCK" "$PLANTED"

check "every run in this part released its lock" '[ -z "$LEAKS" ]'

echo "$passes $failures" > "$T/choices.tally"
) > "$T/choices.out" 2>&1 &
CHOICES=$!; PARTS="$PARTS $CHOICES"

# Part 3
# --- One update at a time ---
# contended <label>: the run that just ended lost to the one holding $HELD.
contended() {
  check "$1: exit 11, says another update is running" '[ "$CODE" -eq 11 ] && says "Another template update is already running" && says "Run /update again in a few minutes."'
  check "$1: nothing moved, nothing called" 'unchanged && [ -z "$STUBS" ]'
  check "$1: the other lock is left alone" '[ -n "$HELD" ] && [ "$(lock_id)" = "$HELD" ]'
}

for pair in manual/manual manual/unattended unattended/manual; do
  fixture "contend-${pair%/*}-${pair#*/}"
  mkdir "$V/.githooks" && echo '#!/bin/sh' > "$V/.githooks/pre-commit" && chmod +x "$V/.githooks/pre-commit" \
    && vg add .githooks && vg commit -qm hook && vg config core.fileMode false || setup_failed "git hook"
  upstream template.md two
  winner=""; [ "${pair%/*}" = manual ] || winner=--unattended
  loser=""; [ "${pair#*/}" = manual ] || loser=--unattended
  spawn "$pair" "$MUTATION" "" "$UPDATER" $winner
  check "$pair: first run reaches branch movement" 'await 1'
  HELD="$(lock_id)"
  chmod -x "$V/.githooks/pre-commit"
  cp "$STATE" "$T/state-before"
  run $loser
  contended "$pair, second run"
  check "$pair, second run: state file and git hook mode untouched" 'cmp -s "$STATE" "$T/state-before" && [ ! -x "$V/.githooks/pre-commit" ]'
  open_gate 1
  finish
  AFTER="$(snapshot)"
  check "$pair, first run: exit 0, both branches updated" '[ "$BG_CODE" -eq 0 ] && [ "$(now main)" = "$TIP" ] && replayed 2'
  check "$pair, first run: lock released" '[ -z "$(lock_id)" ]'
done

# A linked worktree shares the lock, whichever side holds it.
for side in checkout worktree; do
  fixture "linked-$side"
  upstream template.md two
  MAIN_V="$V"; LINKED="$T/linked-$side/linked"
  vg branch topic || setup_failed topic
  if [ "$side" = checkout ]; then
    vg worktree add -q "$LINKED" topic || setup_failed worktree
    HOLDER="$MAIN_V"; OTHER="$LINKED"
  else
    vg checkout -q topic && vg worktree add -q "$LINKED" local/main || setup_failed worktree
    HOLDER="$LINKED"; OTHER="$MAIN_V"
  fi
  V="$HOLDER"; spawn "linked-$side" "$MUTATION" "" "$UPDATER"
  check "linked worktrees, $side holds the lock: reaches branch movement" 'await 1'
  V="$OTHER"; HELD="$(lock_id)"
  run
  contended "linked worktrees, $side holds the lock, other side"
  open_gate 1
  finish
  V="$HOLDER"
  won "linked worktrees, $side holds the lock"
done

# Two runs that both read the lock as free, or as stale, before either takes it.
# race <label> <free or stale> <directory of the second run>
race() {
  local label="$1" first first_code
  if [ "$2" = stale ]; then plant_lock "$DEAD" "$(ago 7200)"; fi
  spawn "$label-a" "$TAKE" "$MUTATION" "$UPDATER"
  first="$GATE $BG"
  check "$label: first run is about to take the lock" 'await 1'
  MAIN_V="$V"; V="$3"
  spawn "$label-b" "$TAKE" "$MUTATION" "$UPDATER"
  V="$MAIN_V"
  check "$label: second run is about to take the lock" 'await 1'
  SECOND="$GATE $BG"
  use_run $first; open_gate 1
  check "$label: first run takes it and reaches branch movement" 'await 2'
  HELD="$(lock_id)"
  use_run $SECOND; open_gate 1
  finish
  check "$label: late second run exits 11 before any branch movement" '[ "$BG_CODE" -eq 11 ] && [ ! -d "$GATE/2.ready" ]'
  check "$label: late second run leaves the new lock alone" '[ -n "$HELD" ] && [ "$(lock_id)" = "$HELD" ]'
  open_gate 2
  use_run $first; open_gate 2
  finish
  won "$label, first run"
}
for state in free stale; do
  fixture "race-$state"
  upstream template.md two
  race "race, $state lock" "$state" "$V"
  fixture "race-$state-linked"
  upstream template.md two
  vg branch topic && vg worktree add -q "$T/race-$state-linked/linked" topic || setup_failed worktree
  race "race, $state lock, linked worktree" "$state" "$T/race-$state-linked/linked"
done

# The same race with both let go together, so either may win.
fixture race-together
upstream template.md two
plant_lock "$DEAD" "$(ago 7200)"
spawn together-a "$TAKE" "$MUTATION" "$UPDATER"; RUN_A="$GATE $BG"
check "race, together: first run is about to take the lock" 'await 1'
spawn together-b "$TAKE" "$MUTATION" "$UPDATER"; RUN_B="$GATE $BG"
check "race, together: second run is about to take the lock" 'await 1'
use_run $RUN_A; open_gate 1
use_run $RUN_B; open_gate 1
AT_MUTATION=0
for r in "$RUN_A" "$RUN_B"; do use_run $r; if await 2; then AT_MUTATION=$((AT_MUTATION + 1)); fi; done
check "race, together: exactly one reaches branch movement" '[ "$AT_MUTATION" -eq 1 ]'
CODES_AB=""
for r in "$RUN_A" "$RUN_B"; do use_run $r; open_gate 2; finish; CODES_AB="$CODES_AB $BG_CODE"; done
check "race, together: one exits 0, the other 11" '[ "$CODES_AB" = " 0 11" ] || [ "$CODES_AB" = " 11 0" ]'
AFTER="$(snapshot)"
check "race, together: updated once, lock released" '[ "$(now main)" = "$TIP" ] && replayed 1 && [ -z "$(lock_id)" ]'

# A signal ends the run, releases the lock and leaves the next run able to finish.
while read -r sig want; do
  fixture "signal-$sig"
  upstream template.md two
  spawn "signal-$sig" "$MUTATION" "" "$UPDATER"
  check "$sig: run holds the lock" 'await 1 && [ -n "$(lock_id)" ]'
  kill -s "$sig" "$BG"
  open_gate 1
  finish
  check "$sig: exit $want, lock released" '[ "$BG_CODE" -eq "$want" ] && [ -z "$(lock_id)" ]'
  run
  check "$sig: next run finishes the update" '[ "$CODE" -eq 0 ] && replayed 1 && [ "$(now main)" = "$TIP" ]'
done <<'EOF'
INT 130
TERM 143
HUP 129
EOF

# The same while git is still taking the lock. The run must wait for that git
# call to end, or the call could take the lock after the cleanup.
while read -r sig want; do
  fixture "signal-take-$sig"
  upstream template.md two
  spawn "signal-take-$sig" "$TAKE" "$MUTATION" "$UPDATER"
  check "$sig while taking the lock: held before the lock exists" 'await 1 && [ -z "$(lock_id)" ]'
  kill -s "$sig" "$BG"
  open_gate 1
  finish
  check "$sig while taking the lock: exit $want, before any branch movement" '[ "$BG_CODE" -eq "$want" ] && [ ! -d "$GATE/2.ready" ]'
  check "$sig while taking the lock: git call has ended, no lock left" '! kill -0 "$(cat "$GATE/1.ready/pid")" 2>/dev/null && [ -z "$(lock_id)" ]'
done <<'EOF'
INT 130
TERM 143
HUP 129
EOF

# The lock comes before every other check.
for what in dirty mid-rebase; do
  conflict_fixture "lock-first-$what"
  if [ "$what" = dirty ]; then echo edited > "$V/shared.md"
  else vg fetch -q origin; vg rebase origin/main >/dev/null 2>&1; fi
  plant_lock "$DEAD" "$(ago 60)"; HELD="$PLANTED"
  run
  contended "recent lock, $what checkout"
done

# held_lock <label> and reclaimed <label>: what the last run did with $PLANTED.
held_lock() { HELD="$PLANTED"; contended "$1"; }
reclaimed() {
  check "$1: taken over, update applied" '[ "$CODE" -eq 0 ] && [ "$(now main)" = "$TIP" ] && replayed 1'
  check "$1: lock released" '[ -z "$(lock_id)" ]'
}

fixture lock-dead-owner
upstream template.md two
plant_lock "$DEAD" "$(ago 3500)"
run
held_lock "dead owner, under an hour old"
check "dead owner, under an hour old: message names the process and the command to clear it" 'says "(process $DEAD)" && says "git update-ref -d refs/vault/update-lock $PLANTED"'
plant_lock "$DEAD" "$(ago 3600)"
run
reclaimed "dead owner, an hour old"

# An old lock whose owner still runs is kept. Replacing a running owner's lock
# also shows that its cleanup leaves the replacement alone.
fixture lock-live-owner
upstream template.md two
spawn live-owner "$MUTATION" "" "$UPDATER"
check "live owner: holds the lock" 'await 1 && [ -n "$(lock_id)" ]'
plant_lock "$BG" "$(ago 7200)"
run
held_lock "live owner, two hours old"
open_gate 1
finish
check "replaced owner: finishes, leaves the replacement lock in place" '[ "$BG_CODE" -eq 0 ] && [ "$(lock_id)" = "$PLANTED" ] && [ "$(cat "$GATE/out" | grep -c "lock")" -eq 0 ]'
run
check "replaced owner, once it has ended: lock taken over and released" '[ "$CODE" -eq 9 ] && [ -z "$(lock_id)" ]'

fixture lock-reused-pid
upstream template.md two
sleep 120 & OTHER_PID=$!
plant_lock "$OTHER_PID" "$(ago 7200)"
run
check "old lock, PID now an unrelated process: it is still running" 'kill -0 "$OTHER_PID"'
reclaimed "old lock, PID now an unrelated process"
kill "$OTHER_PID"; wait "$OTHER_PID" 2>/dev/null

# Simulated Git Bash: cygpath on PATH, not evidence from real Windows. The owner
# is live and named update.sh, so macOS and Linux would keep its old lock.
mkdir "$T/cygpath" "$T/owner" || exit 2
printf '%s\n' '#!/usr/bin/env bash' 'for last; do :; done' 'echo "$last"' > "$T/cygpath/cygpath"
chmod +x "$T/cygpath/cygpath"
echo 'while [ -d "$1" ]; do sleep 1; done' > "$T/owner/update.sh"
"$BASH" "$T/owner/update.sh" "$T/owner" >/dev/null 2>&1 & OWNER=$!
fixture lock-windows
upstream template.md two
plant_lock "$OWNER" "$(ago 7200)"
run
held_lock "old lock, live owner, no cygpath"
RUN_PATH="$T/cygpath:$PATH"
plant_lock "$OWNER" "$(ago 3500)"
run
held_lock "simulated Git Bash, under an hour old"
plant_lock "$OWNER" "$(ago 3600)"
run
RUN_PATH="$PATH"
check "simulated Git Bash, an hour old: owner is still running" 'kill -0 "$OWNER"'
reclaimed "simulated Git Bash, an hour old"
kill "$OWNER"; wait "$OWNER" 2>/dev/null

# An unreadable lock is taken over at once.
for what in garbage no-pid octal-epoch missing-object not-a-blob; do
  fixture "lock-$what"
  upstream template.md two
  case "$what" in
    garbage) PLANTED="$(echo junk | vg hash-object -w --stdin)" ;;
    no-pid) PLANTED="$(echo "epoch=$(ago 60)" | vg hash-object -w --stdin)" ;;
    octal-epoch) PLANTED="$(printf 'pid=%s\nepoch=08\n' "$DEAD" | vg hash-object -w --stdin)" ;;
    missing-object) PLANTED=1111111111111111111111111111111111111111 ;;
    not-a-blob) PLANTED="$(vg rev-parse HEAD)" ;;
  esac
  mkdir -p "$V/.git/refs/vault" && echo "$PLANTED" > "$V/.git/$LOCK" || setup_failed "lock $what"
  run
  reclaimed "unreadable lock ($what)"
done

# Git failing to write the ref is not another update.
for state in free stale; do
  fixture "lock-stuck-$state"
  upstream template.md two
  old_state
  if [ "$state" = stale ]; then plant_lock "$DEAD" "$(ago 7200)"; fi
  mkdir -p "$V/.git/refs/vault" && : > "$V/.git/$LOCK.lock" || setup_failed "stuck lock"
  run
  check "ref lock file left behind, $state lock: exit 1, not 11" '[ "$CODE" -eq 1 ] && says "could not take the update lock" && ! says "already running"'
  check "ref lock file left behind, $state lock: git error and folder shown" 'says "update-lock.lock" && says ".git/refs/vault, then re-run /update"'
  check "ref lock file left behind, $state lock: nothing moved or called, state kept" 'unchanged && state_kept && [ -z "$STUBS" ]'
  hook
  check "ref lock file left behind, $state lock, hook: notified, one-hour retry" 'notified "exit 1" && retrying && unchanged'
  rm -f "$V/.git/$LOCK.lock"
  run
  reclaimed "ref lock file removed, $state lock"
done

fixture take-retry
upstream template.md two
SHIM_MAX=1 run_shim "$TAKE"
check "taking the lock fails once: retried" '[ "$(shim_hits)" = 1 ]'
reclaimed "taking the lock fails once"

fixture release-retry
upstream template.md two
SHIM_MAX=1 run_shim "update-ref -d"
check "releasing the lock fails once: retried, result printed" '[ "$(shim_hits)" = 1 ] && says "released on the second try"'
reclaimed "releasing the lock fails once"
run_shim "update-ref -d"
check "releasing the lock fails twice: exit code kept, command printed" '[ "$(shim_hits)" = 2 ] && [ "$CODE" -eq 9 ] && says "could not be released" && says "git update-ref -d refs/vault/update-lock $(lock_id)"'

# Drive copies of the lock ref: git can still change the lock beside them, but
# git fetch aborts on them, so update.sh has to clear them before it fetches.
fixture lock-junk
upstream template.md two
plant_lock "$DEAD" "$(ago 7200)"
JUNK="$V/.git/refs/vault/update-lock"
echo "$PLANTED" > "$JUNK 2"; : > "$JUNK 13"; echo "$PLANTED" > "$JUNK (1)"; : > "$JUNK.lock 2"
check "junk beside the lock: a plain git fetch fails" '! vg fetch -q origin 2>/dev/null'
NEW="$(echo new | vg hash-object -w --stdin)"
check "junk beside the lock: take-over, refusal, release and take still work" 'vg update-ref "$LOCK" "$NEW" "$PLANTED" && ! vg update-ref "$LOCK" "$PLANTED" "$PLANTED" 2>/dev/null && vg update-ref -d "$LOCK" "$NEW" && vg update-ref "$LOCK" "$PLANTED" ""'
run
reclaimed "junk beside the lock"
check "junk beside the lock: cleared, plain git fetch works again" '[ -z "$(ls "$V/.git/refs/vault" 2>/dev/null)" ] && vg fetch -q origin'

# Drive can copy the whole folder too, and git fetch aborts on that as well.
fixture lock-folder-junk
upstream template.md two
REFS="$V/.git/refs"
HEAD_ID="$(vg rev-parse HEAD)"
mkdir "$REFS/vault 2" "$REFS/vault 13" || setup_failed "folder copies"
echo "$HEAD_ID" > "$REFS/vault 2/update-lock"
echo "$HEAD_ID" > "$REFS/vault 13/update-lock"; : > "$REFS/vault 13/update-lock 2"
check "folder copies: a plain git fetch fails" '! vg fetch -q origin 2>/dev/null'
run
reclaimed "folder copies"
check "folder copies: cleared, plain git fetch works again" '[ ! -e "$REFS/vault 2" ] && [ ! -e "$REFS/vault 13" ] && vg fetch -q origin'

# Anything that is not purely a copy of the lock folder stays. Each case also
# holds an update-lock file, which has to survive with the rest.
for what in other-file other-suffix hidden-file subfolder not-a-number symlink; do
  fixture "lock-folder-$what"
  REFS="$V/.git/refs"; COPY="$REFS/vault 2"
  [ "$what" != not-a-number ] || COPY="$REFS/vault 2b"
  REAL="$COPY"
  if [ "$what" = symlink ]; then REAL="$T/lock-folder-symlink/target"; fi
  mkdir "$REAL" && vg rev-parse HEAD > "$REAL/update-lock" || setup_failed "folder copy"
  case "$what" in
    other-file) echo keep > "$REAL/other" ;;
    other-suffix) echo keep > "$REAL/update-lock 2b" ;;
    hidden-file) echo keep > "$REAL/.hidden" ;;
    subfolder) mkdir "$REAL/update-lock 2" ;;
    symlink) ln -s "$REAL" "$COPY" || setup_failed symlink ;;
  esac
  COPY_BEFORE="$(ls -lAR "$COPY" "$REAL/")"
  run
  check "folder copy kept ($what): contents untouched, lock released" '[ -n "$COPY_BEFORE" ] && [ "$(ls -lAR "$COPY" "$REAL/")" = "$COPY_BEFORE" ] && [ -f "$REAL/update-lock" ] && [ -z "$(lock_id)" ]'
done

# The hook loses to a manual run: logged, silent, state file exactly as it was.
for state in present unterminated absent; do
  fixture "hook-loses-$state"
  upstream template.md two
  case "$state" in
    present) old_state ;;
    unterminated) printf '%s' "$OLD_STATE" > "$STATE" ;;
  esac
  [ "$state" = absent ] || cp "$STATE" "$T/state-before"
  # Held after it takes the lock and before it writes the state file.
  spawn "hook-loses-$state" "rev-parse --verify local/main" "" "$UPDATER"
  check "hook loses, state $state: manual run holds the lock" 'await 1 && [ -n "$(lock_id)" ]'
  HELD="$(lock_id)"
  hook
  check "hook loses, state $state: exit 0, silent, logged" '[ "$CODE" -eq 0 ] && [ -z "$OUT" ] && logged "another update holds the lock"'
  check "hook loses, state $state: nothing moved, lock left alone" 'unchanged && [ -n "$HELD" ] && [ "$(lock_id)" = "$HELD" ]'
  if [ "$state" = absent ]; then check "hook loses, state absent: still absent" '[ "$(state_keys)" = absent ]'
  else check "hook loses, state $state: same bytes" 'cmp -s "$STATE" "$T/state-before"'; fi
  open_gate 1
  finish
  won "hook loses, state $state, manual run"
done

# The manual run starts after the hook has decided to check, but takes the lock first.
fixture hook-loses-late
upstream template.md two
old_state
spawn hook-late "remote get-url origin" "" "$HOOK"; HOOK_RUN="$GATE $BG"
check "hook loses late: hook has passed its throttle, state file untouched" 'await 1 && state_kept'
spawn manual-late "$MUTATION" "" "$UPDATER"; MANUAL_RUN="$GATE $BG"
check "hook loses late: manual run has stamped" 'await 1 && retrying'
cp "$STATE" "$T/state-before"
use_run $HOOK_RUN; open_gate 1; finish
check "hook loses late: exit 0, silent, logged" '[ "$BG_CODE" -eq 0 ] && [ ! -s "$GATE/out" ] && logged "another update holds the lock"'
check "hook loses late: the manual stamp survives" 'cmp -s "$STATE" "$T/state-before"'
use_run $MANUAL_RUN; open_gate 1; finish
won "hook loses late, manual run"
check "hook loses late, manual run: daily stamp" 'stamped'

fixture hook-wins
upstream template.md two
old_state
spawn hook-wins "$MUTATION" "" "$HOOK"
check "hook wins: its updater reaches branch movement" 'await 1'
HELD="$(lock_id)"
run
contended "hook wins, manual run"
open_gate 1
finish
won "hook wins, hook"
check "hook wins: daily stamp" 'stamped'

# The lock file that older hooks used means nothing now.
fixture old-lock-file
upstream template.md two
old_state
printf 'pid=%s\nepoch=%s\n' "$$" "$(date +%s)" > "$V/.git/.update-template.lock"
hook
check "old lock file left behind: hook still updates" '[ "$CODE" -eq 0 ] && notified "Template updated automatically." && [ "$(now main)" = "$TIP" ] && stamped'

wait "$PATHS"; PATHS_RC=$?
wait "$OUTCOMES"; OUTCOMES_RC=$?
wait "$CHOICES"; CHOICES_RC=$?
PARTS=""
cat "$T/paths.out" "$T/outcomes.out" "$T/choices.out"
# A part that stopped early has already said why.
[ "$PATHS_RC" -eq 0 ] || exit "$PATHS_RC"
[ "$OUTCOMES_RC" -eq 0 ] || exit "$OUTCOMES_RC"
[ "$CHOICES_RC" -eq 0 ] || exit "$CHOICES_RC"
for part in paths outcomes choices; do
  read -r p f < "$T/$part.tally" || exit 1
  passes=$((passes + p)); failures=$((failures + f))
done

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
