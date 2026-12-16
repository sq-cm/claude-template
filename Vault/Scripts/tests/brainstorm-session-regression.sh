#!/usr/bin/env bash
# Regression test for .claude/skills/brainstorming/scripts/stop-server.sh:
# stopping a session deletes its directory only when it is a launcher-made
# ephemeral session (basename brainstorm-<digits>-<digits>, physical parent
# exactly /tmp or /private/tmp, not a symbolic link) and only after the
# session's own server was proved and killed. Everything else is kept.
#
# Runs the real stop-server.sh against synthetic sessions. Each "server" is a
# stub bash process that carries the launcher's --brainstorm-server-id=<id>
# argument and nothing else (no Node, no port). Ephemeral fixtures must sit
# directly under the real /tmp, so the test makes them there with a plain
# mkdir, records each path as it is made, and the one EXIT trap removes
# exactly those paths, any stub still alive, and $T. Nothing is removed by
# pattern.
#
# Exit 0: every case passed. Exit 1: at least one case failed.
# Exit 2: a prerequisite or fixture step failed; that is not a pass.
#
# Layout for later plans (274-276): shared helpers first, then one marked
# section per plan. Add cases in a new section above the summary and reuse
# the helpers, counters, $T and the trap; do not add a second trap.

set -u

STOP="${BRAINSTORM_STOP_SERVER:-.claude/skills/brainstorming/scripts/stop-server.sh}"
[ -f "$STOP" ] || { echo "Cannot find $STOP. Run this from the repo root."; exit 2; }
STOP="$(cd "$(dirname "$STOP")" && pwd)/$(basename "$STOP")"

# ---------------------------------------------------------------------------
# Prerequisites
# ---------------------------------------------------------------------------

# stop-server.sh reads /proc/<pid>/cmdline where it exists, otherwise ps.
if [ ! -r "/proc/$$/cmdline" ]; then
  command -v ps >/dev/null 2>&1 || { echo "ps not found and /proc is not readable: cannot prove a stub's identity"; exit 2; }
  ps -ww -p "$$" -o command= >/dev/null 2>&1 || { echo "ps -ww -p <pid> -o command= does not work here"; exit 2; }
fi
for c in mkdir ln rm uname sleep date; do
  command -v "$c" >/dev/null 2>&1 || { echo "$c not found"; exit 2; }
done
[ -d /tmp ] && [ -w /tmp ] || { echo "/tmp is missing or not writable"; exit 2; }
TMP_PHYS="$(cd /tmp && pwd -P)" || { echo "cannot resolve /tmp"; exit 2; }
case "$TMP_PHYS" in
  /tmp|/private/tmp) ;;
  *) echo "/tmp resolves to $TMP_PHYS, not /tmp or /private/tmp; the ephemeral cases cannot hold here"; exit 2 ;;
esac

# ---------------------------------------------------------------------------
# Fixture: one $T, one trap
# ---------------------------------------------------------------------------

TMP_PATHS=()   # paths this run made directly under the real /tmp
STUB_PIDS=()   # stub processes this run started ...
STUB_IDS=()    # ... and the instance id each one carries

# stub_has_id <pid> <id>: the process carries --brainstorm-server-id=<id> as
# one argument. Same test as stop-server.sh (/proc first, then ps).
stub_has_id() {
  local pid="$1" arg="--brainstorm-server-id=$2" a line
  kill -0 "$pid" 2>/dev/null || return 1
  if [ -r "/proc/$pid/cmdline" ]; then
    while IFS= read -r -d '' a || [ -n "$a" ]; do
      [ "$a" = "$arg" ] && return 0
    done < "/proc/$pid/cmdline"
    return 1
  fi
  line="$(ps -ww -p "$pid" -o command= 2>/dev/null)" || return 1
  case " $line " in
    *" $arg "*) return 0 ;;
  esac
  return 1
}

cleanup() {
  local i=0 p
  while [ "$i" -lt "${#STUB_PIDS[@]}" ]; do
    if stub_has_id "${STUB_PIDS[$i]}" "${STUB_IDS[$i]}"; then
      kill "${STUB_PIDS[$i]}" 2>/dev/null
    fi
    i=$((i + 1))
  done
  i=0
  while [ "$i" -lt "${#TMP_PATHS[@]}" ]; do
    p="${TMP_PATHS[$i]}"
    # Recorded paths are single components directly under /tmp, no trailing
    # slash, so a recorded symbolic link is removed as a link.
    case "$p" in
      /tmp/?*) rm -rf -- "$p" ;;
    esac
    i=$((i + 1))
  done
  rm -rf "$T"
}

T=$(mktemp -d "${TMPDIR:-/tmp}/brainstorm-session-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap cleanup EXIT

# ---------------------------------------------------------------------------
# Counters and result helpers
# ---------------------------------------------------------------------------

failures=0
passes=0
skips=0

ok()   { echo "pass  $1"; passes=$((passes + 1)); }
bad()  { echo "FAIL  $1: $2"; failures=$((failures + 1)); }
skip() { echo "SKIP (not run): $1"; skips=$((skips + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }
setup_fail() { echo "setup failed: $1"; exit 2; }

# ---------------------------------------------------------------------------
# Session helpers
# ---------------------------------------------------------------------------

RUN_N=0
EPOCH="$(date +%s)"
MOCKUP='<p>brainstorm-session-regression mockup</p>'

# next_num: sets NUM to digits unique to this run (shell PID + counter).
next_num() { RUN_N=$((RUN_N + 1)); NUM="$(printf '%d%03d' "$$" "$RUN_N")"; }

# next_server_id: sets SERVER_ID to a fresh 43-character instance id.
next_server_id() {
  RUN_N=$((RUN_N + 1))
  SERVER_ID="$(printf 'brainstorm_regression_%010d%06d%05d' "$$" "$RUN_N" "$RANDOM")"
}

# make_tmp_dir </tmp/name>: plain mkdir of a new directory directly under
# /tmp, recorded for the trap. Never adopts an existing path.
make_tmp_dir() {
  case "$1" in
    /tmp/*/*|/tmp/) setup_fail "$1 is not a single name directly under /tmp" ;;
    /tmp/?*) ;;
    *) setup_fail "$1 is not directly under /tmp" ;;
  esac
  if [ -e "$1" ] || [ -L "$1" ]; then setup_fail "$1 already exists; not adopting it"; fi
  mkdir "$1" || setup_fail "mkdir $1"
  TMP_PATHS[${#TMP_PATHS[@]}]="$1"
}

# make_tmp_link <target> </tmp/name>: a new symbolic link directly under
# /tmp, recorded for the trap. Never adopts an existing path.
make_tmp_link() {
  case "$2" in
    /tmp/*/*|/tmp/) setup_fail "$2 is not a single name directly under /tmp" ;;
    /tmp/?*) ;;
    *) setup_fail "$2 is not directly under /tmp" ;;
  esac
  if [ -e "$2" ] || [ -L "$2" ]; then setup_fail "$2 already exists; not adopting it"; fi
  ln -s "$1" "$2" || setup_fail "ln -s $1 $2"
  [ -L "$2" ] || setup_fail "$2 is not the link just made"
  TMP_PATHS[${#TMP_PATHS[@]}]="$2"
}

# populate_session <existing dir>: content/mockup.html and an empty state/.
populate_session() {
  mkdir "$1/content" "$1/state" || setup_fail "session tree in $1"
  printf '%s\n' "$MOCKUP" > "$1/content/mockup.html" || setup_fail "mockup in $1"
}

# start_stub <id>: a long-lived process that really carries
# --brainstorm-server-id=<id>. It is started from a subshell that exits at
# once, so the stub is reparented and reaped by init/launchd when killed
# (a child of this shell would linger as a zombie and stop-server.sh would
# report "process still running"). It ends by itself after about 120 s.
# Sets STUB_PID and records it for the trap.
start_stub() {
  local i=0
  STUB_PID="$(bash -c 'i=0; while [ "$i" -lt 120 ]; do sleep 1; i=$((i + 1)); done' \
    brainstorm-regression-stub "--brainstorm-server-id=$1" </dev/null >/dev/null 2>&1 & echo $!)"
  [ -n "$STUB_PID" ] || setup_fail "stub did not start"
  STUB_PIDS[${#STUB_PIDS[@]}]="$STUB_PID"
  STUB_IDS[${#STUB_IDS[@]}]="$1"
  while ! stub_has_id "$STUB_PID" "$1"; do
    i=$((i + 1))
    [ "$i" -le 50 ] || setup_fail "stub $STUB_PID never showed --brainstorm-server-id=$1"
    sleep 0.1
  done
}

# arm_session <session dir> [pid-file id]: writes a fresh instance id to
# state/server-instance-id, starts a stub carrying it and writes the stub's
# PID to state/server.pid. With a second argument the stub carries that id
# instead (a live process that is not this session's server). Sets STUB_PID.
arm_session() {
  next_server_id
  printf '%s\n' "$SERVER_ID" > "$1/state/server-instance-id" || setup_fail "instance id in $1"
  start_stub "${2:-$SERVER_ID}"
  printf '%s\n' "$STUB_PID" > "$1/state/server.pid" || setup_fail "pid file in $1"
}

# run_stop <session path as passed>: sets STOP_OUT and STOP_CODE.
STOP_OUT=""
STOP_CODE=0
run_stop() { STOP_OUT="$(cd "$T" && bash "$STOP" "$1" 2>&1)"; STOP_CODE=$?; }

# Assertion snippets (eval'd by check).
stopped='[ "$STOP_CODE" -eq 0 ] && [ "$STOP_OUT" = "{\"status\": \"stopped\"}" ]'
survives() { [ -f "$1/content/mockup.html" ] && [ "$(cat "$1/content/mockup.html")" = "$MOCKUP" ]; }
gone() { [ ! -e "$1" ] && [ ! -L "$1" ]; }

# ===========================================================================
# plan 273: delete only launcher-made ephemeral sessions under /tmp
# ===========================================================================

# 1. Persistent project at a literal /tmp/<name>/.superpowers/brainstorm/
#    <digits>-<digits>. $T is not used: on macOS it resolves under
#    /private/var/folders, so it never starts with /tmp/ and would pass
#    before the fix.
next_num
P1="/tmp/brainstorm-session-regression-project-$NUM"
make_tmp_dir "$P1"
next_num
S1="$P1/.superpowers/brainstorm/$NUM-$EPOCH"
mkdir -p "$S1" || setup_fail "mkdir -p $S1"
populate_session "$S1"
arm_session "$S1"
run_stop "$S1"
check "273.1 persistent project under /tmp: reply is stopped" "$stopped"
check "273.1 persistent project under /tmp: stub killed" '! kill -0 "$STUB_PID" 2>/dev/null'
check "273.1 persistent project under /tmp: content file survives" 'survives "$S1"'

# 2. Genuine ephemeral session /tmp/brainstorm-<digits>-<digits>, passed as /tmp/...
next_num
S2="/tmp/brainstorm-$NUM-$EPOCH"
make_tmp_dir "$S2"
populate_session "$S2"
arm_session "$S2"
run_stop "$S2"
check "273.2 ephemeral /tmp session: reply is stopped" "$stopped"
check "273.2 ephemeral /tmp session: directory deleted" 'gone "$S2"'

# 3. The same kind of session passed as /private/tmp/... (macOS only).
if [ "$(uname -s)" = "Darwin" ] && [ "$TMP_PHYS" = "/private/tmp" ]; then
  next_num
  S3="/tmp/brainstorm-$NUM-$EPOCH"
  make_tmp_dir "$S3"
  populate_session "$S3"
  arm_session "$S3"
  run_stop "/private$S3"
  check "273.3 ephemeral session passed as /private/tmp: reply is stopped" "$stopped"
  check "273.3 ephemeral session passed as /private/tmp: directory deleted" 'gone "$S3"'
else
  skip "273.3 /private/tmp spelling needs macOS, where /tmp resolves to /private/tmp"
fi

# 4. Non-matching basenames directly under /tmp: kept.
next_num
S4A="/tmp/brainstormx-$NUM-$EPOCH"
make_tmp_dir "$S4A"
populate_session "$S4A"
arm_session "$S4A"
run_stop "$S4A"
check "273.4a /tmp/brainstormx-<d>-<d>: reply is stopped" "$stopped"
check "273.4a /tmp/brainstormx-<d>-<d>: content file survives" 'survives "$S4A"'

next_num
S4B="/tmp/brainstorm-abc$NUM-$EPOCH"
make_tmp_dir "$S4B"
populate_session "$S4B"
arm_session "$S4B"
run_stop "$S4B"
check "273.4b /tmp/brainstorm-abc<d>-<d>: reply is stopped" "$stopped"
check "273.4b /tmp/brainstorm-abc<d>-<d>: content file survives" 'survives "$S4B"'

# 5. Matching basename under a parent that is not /tmp (under $T): kept.
next_num
S5="$T/case5/brainstorm-$NUM-$EPOCH"
mkdir -p "$S5" || setup_fail "mkdir -p $S5"
populate_session "$S5"
arm_session "$S5"
run_stop "$S5"
check "273.5 matching basename outside /tmp: reply is stopped" "$stopped"
check "273.5 matching basename outside /tmp: content file survives" 'survives "$S5"'

# 6. Ephemeral session passed with a trailing slash. Expected: trailing
#    slashes are stripped before the checks, so a real, non-linked
#    ephemeral directory given as /tmp/brainstorm-<d>-<d>/ is still deleted.
next_num
S6="/tmp/brainstorm-$NUM-$EPOCH"
make_tmp_dir "$S6"
populate_session "$S6"
arm_session "$S6"
run_stop "$S6/"
check "273.6 ephemeral session with trailing slash: reply is stopped" "$stopped"
check "273.6 ephemeral session with trailing slash: directory deleted" 'gone "$S6"'

# 7. A symbolic link /tmp/brainstorm-<d>-<d> pointing at a real session
#    directory under $T. Whether passed without or with a trailing slash,
#    the link itself, the target directory and its content must all survive:
#    a linked session is never deleted. (With a trailing slash, [ -L x/ ] is
#    false and BSD rm -rf follows the link.)
next_num
L7A_TARGET="$T/case7a-target"
mkdir "$L7A_TARGET" || setup_fail "mkdir $L7A_TARGET"
populate_session "$L7A_TARGET"
L7A="/tmp/brainstorm-$NUM-$EPOCH"
make_tmp_link "$L7A_TARGET" "$L7A"
arm_session "$L7A_TARGET"
run_stop "$L7A"
check "273.7a linked session, no trailing slash: reply is stopped" "$stopped"
check "273.7a linked session, no trailing slash: target directory survives" '[ -d "$L7A_TARGET" ] && [ ! -L "$L7A_TARGET" ]'
check "273.7a linked session, no trailing slash: target content survives" 'survives "$L7A_TARGET"'
check "273.7a linked session, no trailing slash: link itself survives" '[ -L "$L7A" ]'

next_num
L7B_TARGET="$T/case7b-target"
mkdir "$L7B_TARGET" || setup_fail "mkdir $L7B_TARGET"
populate_session "$L7B_TARGET"
L7B="/tmp/brainstorm-$NUM-$EPOCH"
make_tmp_link "$L7B_TARGET" "$L7B"
arm_session "$L7B_TARGET"
run_stop "$L7B/"
check "273.7b linked session, trailing slash: reply is stopped" "$stopped"
check "273.7b linked session, trailing slash: target directory survives" '[ -d "$L7B_TARGET" ] && [ ! -L "$L7B_TARGET" ]'
check "273.7b linked session, trailing slash: target content survives" 'survives "$L7B_TARGET"'
check "273.7b linked session, trailing slash: link itself survives" '[ -L "$L7B" ]'

# 8. Stale PID: the PID file names a live process that carries a different
#    instance id, so it is not this session's server. Nothing is signalled
#    or deleted, even for a genuine ephemeral directory.
next_num
S8="/tmp/brainstorm-$NUM-$EPOCH"
make_tmp_dir "$S8"
populate_session "$S8"
next_server_id
OTHER_ID="$SERVER_ID"
arm_session "$S8" "$OTHER_ID"
run_stop "$S8"
check "273.8 stale PID: reply is stale_pid" '[ "$STOP_CODE" -eq 0 ] && [ "$STOP_OUT" = "{\"status\": \"stale_pid\"}" ]'
check "273.8 stale PID: unrelated process not signalled" 'stub_has_id "$STUB_PID" "$OTHER_ID"'
check "273.8 stale PID: content file survives" 'survives "$S8"'

# 9. No PID file: not_running, nothing signalled or deleted. A stub carrying
#    the session's own id is running but is not named by any PID file.
next_num
S9="/tmp/brainstorm-$NUM-$EPOCH"
make_tmp_dir "$S9"
populate_session "$S9"
next_server_id
printf '%s\n' "$SERVER_ID" > "$S9/state/server-instance-id" || setup_fail "instance id in $S9"
start_stub "$SERVER_ID"
run_stop "$S9"
check "273.9 no PID file: reply is not_running" '[ "$STOP_CODE" -eq 0 ] && [ "$STOP_OUT" = "{\"status\": \"not_running\"}" ]'
check "273.9 no PID file: running stub not signalled" 'stub_has_id "$STUB_PID" "$SERVER_ID"'
check "273.9 no PID file: content file survives" 'survives "$S9"'

# 10. Parent reached through a linked directory and "..". The real session
#     is $T/<base>/brainstorm-<d>-<d>; /tmp/<link> points at $T/<base>/target.
#     Stop is called with /tmp/<link>/../brainstorm-<d>-<d>. Read as text the
#     parent collapses to /tmp, but the kernel follows the link, so the
#     physical parent is $T/<base>, not /tmp: the session must survive. No
#     /tmp/brainstorm-<d>-<d> with the same numbers may exist, so only the
#     path arithmetic is tested.
next_num
B10="$T/case10"
mkdir "$B10" "$B10/target" || setup_fail "mkdir $B10 and $B10/target"
N10="brainstorm-$NUM-$EPOCH"
S10="$B10/$N10"
mkdir "$S10" || setup_fail "mkdir $S10"
populate_session "$S10"
if [ -e "/tmp/$N10" ] || [ -L "/tmp/$N10" ]; then setup_fail "/tmp/$N10 exists; case 273.10 would not test path arithmetic alone"; fi
next_num
L10="/tmp/brainstorm-session-regression-link-$NUM"
make_tmp_link "$B10/target" "$L10"
arm_session "$S10"
run_stop "$L10/../$N10"
check "273.10 /tmp/<link>/../<session>: reply is stopped" "$stopped"
check "273.10 /tmp/<link>/../<session>: session directory under \$T survives" '[ -d "$S10" ] && [ ! -L "$S10" ]'
check "273.10 /tmp/<link>/../<session>: content file survives" 'survives "$S10"'

# ===========================================================================
# end of plan 273 section (plans 274-276 add their sections above this line)
# ===========================================================================

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed, $skips skipped)"; exit 1
fi
echo "RESULT: PASS ($passes checks, $skips skipped)"
exit 0
