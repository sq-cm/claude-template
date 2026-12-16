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
# Also runs a scratch copy of start-server.sh against a stub Node (plans 274
# and 275): incomplete options are refused, and the project folder is resolved
# before the launcher changes directory. Plan 298 renders the companion pages
# from a copy of server.cjs without starting it.
#
# BRAINSTORM_STOP_SERVER and BRAINSTORM_START_SERVER point the test at other
# copies of the two scripts; BRAINSTORM_SERVER_DIR at another folder holding
# server.cjs, frame-template.html and helper.js.
#
# Exit 0: every case passed. Exit 1: at least one case failed.
# Exit 2: a prerequisite or fixture step failed; that is not a pass.
#
# Layout for later plans: shared helpers first, then one marked
# section per plan. Add cases in a new section above the summary and reuse
# the helpers, counters, $T and the trap; do not add a second trap.

set -u

STOP="${BRAINSTORM_STOP_SERVER:-.claude/skills/brainstorming/scripts/stop-server.sh}"
[ -f "$STOP" ] || { echo "Cannot find $STOP. Run this from the repo root."; exit 2; }
STOP="$(cd "$(dirname "$STOP")" && pwd)/$(basename "$STOP")"
START="${BRAINSTORM_START_SERVER:-.claude/skills/brainstorming/scripts/start-server.sh}"
[ -f "$START" ] || { echo "Cannot find $START. Run this from the repo root."; exit 2; }
START="$(cd "$(dirname "$START")" && pwd)/$(basename "$START")"
SERVER_DIR="${BRAINSTORM_SERVER_DIR:-.claude/skills/brainstorming/scripts}"
[ -f "$SERVER_DIR/server.cjs" ] || { echo "Cannot find $SERVER_DIR/server.cjs. Run this from the repo root."; exit 2; }
SERVER_DIR="$(cd "$SERVER_DIR" && pwd)"

# ---------------------------------------------------------------------------
# Prerequisites
# ---------------------------------------------------------------------------

# stop-server.sh reads /proc/<pid>/cmdline where it exists, otherwise ps.
if [ ! -r "/proc/$$/cmdline" ]; then
  command -v ps >/dev/null 2>&1 || { echo "ps not found and /proc is not readable: cannot prove a stub's identity"; exit 2; }
  ps -ww -p "$$" -o command= >/dev/null 2>&1 || { echo "ps -ww -p <pid> -o command= does not work here"; exit 2; }
fi
for c in mkdir ln rm uname sleep date bash cat chmod cmp cp cut env grep ls nohup tr wc; do
  command -v "$c" >/dev/null 2>&1 || { echo "$c not found"; exit 2; }
done
# launch.py (below) gives every launcher call its hard timeout.
python3 -I -c 'import json, resource, subprocess' >/dev/null 2>&1 || { echo "python3 not found or not working: cannot bound a launcher call"; exit 2; }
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

# ---------------------------------------------------------------------------
# Launcher helpers (plans 274 and 275)
# ---------------------------------------------------------------------------
# start-server.sh is copied alone into a fresh scripts folder for every case
# and run with a stub `node` first on PATH. There is no server.cjs beside the
# copy, so the real server cannot start even if the stub were bypassed.

# The stub writes what server.cjs writes (state/server-info, the port file and
# the token file, all resolved from its own working directory), records what it
# was given in $BRS_STUB_REC, prints a synthetic server-started line and exits.
# With BRS_STUB_MODE=linger it stays up, for background mode, until it is
# killed or 20 s have passed.
STUB_BIN="$T/stub-bin"
mkdir "$STUB_BIN" || setup_fail "mkdir $STUB_BIN"
cat > "$STUB_BIN/node" <<'STUB' || setup_fail "write the node stub"
#!/usr/bin/env bash
rec="${BRS_STUB_REC:?}"
echo call >> "$rec/calls"
printf '%s\n' "$$" > "$rec/pid"
for a in "$@"; do
  case "$a" in --brainstorm-server-id=*) printf '%s\n' "${a#*=}" > "$rec/id" ;; esac
done
printf '%s\n' "${BRAINSTORM_DIR-}" > "$rec/dir"
printf '%s\n' "${BRAINSTORM_PORT_FILE-}" > "$rec/port_file"
printf '%s\n' "${BRAINSTORM_TOKEN_FILE-}" > "$rec/token_file"
printf '%s\n' "${BRAINSTORM_HOST-}" > "$rec/host"
printf '%s\n' "${BRAINSTORM_URL_HOST-}" > "$rec/url_host"
printf '%s\n' "${BRAINSTORM_IDLE_TIMEOUT_MS-}" > "$rec/idle_ms"
d="${BRAINSTORM_DIR:?}"
[ -d "$d/content" ] && [ -d "$d/state" ] && echo yes > "$rec/dirs_ready"
mkdir -p -- "$d/content" "$d/state"
echo stub > "$d/state/server-info"
[ -n "${BRAINSTORM_PORT_FILE:-}" ] && echo 50000 > "$BRAINSTORM_PORT_FILE"
[ -n "${BRAINSTORM_TOKEN_FILE:-}" ] && echo stub > "$BRAINSTORM_TOKEN_FILE"
echo '{"type":"server-started","stub":true}'
[ "${BRS_STUB_MODE:-}" = linger ] || exit 0
SECONDS=0
while [ "$SECONDS" -lt 20 ]; do sleep 0.1; done
STUB
chmod +x "$STUB_BIN/node" || setup_fail "chmod the node stub"

# launch.py <result dir> <timeout s> <working dir> <launcher> [args...]
# Runs the launcher in its own process group with a hard timeout. Writes out,
# err, code (exit code, or "timeout"), kind (what stdout is) and, when the
# launcher made one, tmp_session (the exact /tmp/brainstorm-<pid>-<epoch>).
# The CPU limit ends a looping launcher even if this process is killed.
cat > "$T/launch.py" <<'PY' || setup_fail "write launch.py"
import json, os, resource, shutil, signal, subprocess, sys, time

res, limit, cwd, launcher = sys.argv[1], float(sys.argv[2]), sys.argv[3], sys.argv[4]
env = {k: v for k, v in os.environ.items()
       if not k.startswith("BRAINSTORM_")
       and k not in ("CODEX_CI", "CDPATH", "MSYSTEM", "BASH_ENV")}
for name in ("CDPATH", "BASH_ENV"):
    if os.environ.get("BRS_" + name):
        env[name] = os.environ["BRS_" + name]


def put(name, value):
    with open(os.path.join(res, name), "w") as f:
        f.write(str(value) + "\n")


def cpu_limit():
    hard = resource.getrlimit(resource.RLIMIT_CPU)[1]
    resource.setrlimit(resource.RLIMIT_CPU, (int(limit) + 5, hard))


def stop(signum, frame):
    raise SystemExit(128 + signum)


def tmp_sessions(pid, first):
    # $$ in the launcher is the PID started here; its epoch is in this window.
    paths = ["/tmp/brainstorm-%d-%d" % (pid, e) for e in range(first, int(time.time()) + 1)]
    return [p for p in paths if os.path.isdir(p) and not os.path.islink(p)]


for s in (signal.SIGTERM, signal.SIGINT, signal.SIGHUP):
    signal.signal(s, stop)

first = int(time.time())
proc = None
finished = False
try:
    with open(os.path.join(res, "out"), "wb") as out, open(os.path.join(res, "err"), "wb") as err:
        proc = subprocess.Popen(["bash", launcher] + sys.argv[5:], cwd=cwd, env=env,
                                stdin=subprocess.DEVNULL, stdout=out, stderr=err,
                                start_new_session=True, preexec_fn=cpu_limit)
        try:
            code = proc.wait(timeout=limit)
        except subprocess.TimeoutExpired:
            os.killpg(proc.pid, signal.SIGKILL)
            proc.wait()
            code = "timeout"
    with open(os.path.join(res, "out"), encoding="utf-8", errors="replace") as f:
        text = f.read()
    kind = "other"
    try:
        data = json.loads(text)
        if len(text.splitlines()) == 1 and isinstance(data, dict):
            if list(data) == ["error"] and isinstance(data["error"], str) and data["error"]:
                kind = "error"
            elif data.get("type") == "server-started":
                kind = "started"
    except ValueError:
        pass
    put("kind", kind)
    for p in tmp_sessions(proc.pid, first):
        put("tmp_session", p)
    put("code", code)
    finished = True
finally:
    if proc is not None and not finished:
        if proc.returncode is None:
            os.killpg(proc.pid, signal.SIGKILL)
            proc.wait()
        for p in tmp_sessions(proc.pid, first):
            shutil.rmtree(p, ignore_errors=True)
PY

# new_start_case: a fresh folder for one launcher call. Sets CASE (holding
# scripts/, caller/ and project/), CALLER (the launcher's working directory)
# and REC, and resets the per-call settings below.
START_N=0
new_start_case() {
  START_N=$((START_N + 1))
  CASE="$T/start/$START_N"
  CALLER="$CASE/caller"
  REC="$CASE/rec"
  mkdir -p "$CASE/scripts" "$CALLER" "$CASE/project" "$REC" || setup_fail "case folder $CASE"
  cp "$START" "$CASE/scripts/start-server.sh" || setup_fail "copy of the launcher"
  START_LIMIT=15      # hard timeout in seconds
  START_STUB=exit     # exit | linger
  START_CDPATH=""     # exported to the launcher when not empty
  START_BASH_ENV=""   # the same, as BASH_ENV: a file the launcher's shell reads first
}

# rec_get <name>: prints a recorded value, or nothing.
rec_get() { if [ -f "$REC/$1" ]; then cat "$REC/$1"; fi; }

# end_stub <pid> <id>: ends a lingering stub, only while it carries <id>.
end_stub() {
  local i=0
  stub_has_id "$1" "$2" && kill "$1" 2>/dev/null
  while stub_has_id "$1" "$2"; do
    i=$((i + 1))
    [ "$i" -le 50 ] || { kill -9 "$1" 2>/dev/null; setup_fail "stub $1 ignored SIGTERM"; }
    sleep 0.1
  done
}

# run_start [args...]: runs this case's launcher copy from $CALLER. Sets
# START_OUT, START_CODE, START_KIND (error | started | other), START_TMP (the
# /tmp session it made, if any) and NODE_PID, NODE_ID, NODE_DIR (empty when
# Node was not called). Any stub has ended when this returns.
run_start() {
  PATH="$STUB_BIN:$PATH" BRS_STUB_REC="$REC" BRS_STUB_MODE="$START_STUB" BRS_CDPATH="$START_CDPATH" \
    BRS_BASH_ENV="$START_BASH_ENV" \
    python3 -I "$T/launch.py" "$REC" "$START_LIMIT" "$CALLER" "$CASE/scripts/start-server.sh" "$@" \
    || setup_fail "launch.py could not run the launcher"
  START_OUT="$(rec_get out)"
  START_CODE="$(rec_get code)"
  START_KIND="$(rec_get kind)"
  START_TMP="$(rec_get tmp_session)"
  NODE_PID="$(rec_get pid)"
  NODE_ID="$(rec_get id)"
  NODE_DIR="$(rec_get dir)"
  [ -z "$START_TMP" ] || TMP_PATHS[${#TMP_PATHS[@]}]="$START_TMP"
  if [ -n "$NODE_PID" ] && [ -n "$NODE_ID" ]; then
    STUB_PIDS[${#STUB_PIDS[@]}]="$NODE_PID"
    STUB_IDS[${#STUB_IDS[@]}]="$NODE_ID"
    end_stub "$NODE_PID" "$NODE_ID"
  fi
}

# start_check <name> <expression>: check, with what the launcher did in the
# failure line.
start_check() {
  if eval "$2"; then ok "$1"; return; fi
  if [ "$START_CODE" = timeout ]; then
    bad "$1" "launcher killed after the $START_LIMIT s timeout"
  else
    bad "$1" "exit $START_CODE, stdout [$START_OUT], Node got BRAINSTORM_DIR [${NODE_DIR:-not called}]"
  fi
}

# Assertion snippets and helpers for launcher cases.
no_node='[ ! -e "$REC/calls" ]'
one_node='[ "$(rec_get calls)" = call ]'
empty_dir() { [ -d "$1" ] && [ -z "$(ls -A "$1")" ]; }
scripts_clean() { [ "$(ls -A "$CASE/scripts")" = start-server.sh ]; }
no_session() { [ -z "$START_TMP" ] && empty_dir "$CALLER" && empty_dir "$CASE/project" && scripts_clean; }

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
# plan 274: an option without a usable value is refused at once
# ===========================================================================

# reject_case <option> <no value|empty value|--foreground as value>
# --foreground comes first, so a launcher that accepts the option goes
# straight to Node and the failure shows as a Node call. The options other
# than --project-dir get a valid project, which keeps the session under $T.
reject_case() {
  local opt="$1" label="274 $1, $2"
  new_start_case
  START_LIMIT=5
  WANT="{\"error\": \"$opt requires a value\"}"
  case "$2" in
    "no value")              set -- "$opt" ;;
    "empty value")           set -- "$opt" "" ;;
    "--foreground as value") set -- "$opt" --foreground ;;
    *) setup_fail "unknown reject_case kind $2" ;;
  esac
  [ "$opt" = --project-dir ] || set -- --project-dir "$CASE/project" "$@"
  run_start --foreground "$@"
  start_check "$label: exact error and exit 1" '[ "$START_CODE" = 1 ] && [ "$START_OUT" = "$WANT" ]'
  start_check "$label: Node not called" "$no_node"
  start_check "$label: no session folder" 'no_session'
}

for opt in --project-dir --host --url-host --idle-timeout-minutes; do
  for kind in "no value" "empty value" "--foreground as value"; do
    reject_case "$opt" "$kind"
  done
done

# Controls: these hold before and after the fix.
new_start_case
P="$CASE/project/with two spaces"
mkdir "$P" || setup_fail "mkdir $P"
run_start --project-dir "$P" --host 127.0.0.2 --url-host brainstorm.invalid --idle-timeout-minutes 5 --foreground
start_check "274 control, all four options valid: started, exit 0" '[ "$START_CODE" = 0 ] && [ "$START_KIND" = started ]'
start_check "274 control, all four options valid: Node called once" "$one_node"
start_check "274 control, all four options valid: values reach Node" \
  '[ "$(rec_get host)" = 127.0.0.2 ] && [ "$(rec_get url_host)" = brainstorm.invalid ] && [ "$(rec_get idle_ms)" = 300000 ]'
start_check "274 control, all four options valid: session is in the project" \
  'case "$NODE_DIR" in "$P/.superpowers/brainstorm/"?*) [ -d "$NODE_DIR" ] ;; *) false ;; esac'

new_start_case
run_start --foreground --project-dir "$CASE/project" --idle-timeout-minutes 0
start_check "274 control, timeout zero: existing error and exit 1" \
  '[ "$START_CODE" = 1 ] && [ "$START_OUT" = "{\"error\": \"--idle-timeout-minutes must be a positive integer\"}" ]'
start_check "274 control, timeout zero: no Node call, no session folder" "$no_node && no_session"

new_start_case
run_start --foreground --project-dir "$CASE/project" --no-such-option
start_check "274 control, unknown option: existing error and exit 1" \
  '[ "$START_CODE" = 1 ] && [ "$START_OUT" = "{\"error\": \"Unknown argument: --no-such-option\"}" ]'
start_check "274 control, unknown option: no Node call, no session folder" "$no_node && no_session"

# A folder whose name starts with two hyphens is still reachable as ./--name.
new_start_case
run_start --foreground --project-dir ./--name
start_check "274 control, --project-dir ./--name: accepted" \
  '[ "$START_CODE" = 0 ] && [ "$(rec_get calls)" = call ] && [ -d "$CALLER/--name/.superpowers/brainstorm" ]'

# ===========================================================================
# plan 275: the project folder is resolved before the working directory changes
# ===========================================================================

# path_case <label> <foreground|background> <path as typed> <physical root>
# Call new_start_case and build the fixture first. The caller's folder is
# never the scripts folder, so a path passed on unresolved lands in the wrong
# place.
path_case() {
  local label="275 $1, $2" log=true
  ROOT="$4"
  if [ "$2" = background ]; then START_STUB=linger; log='grep -q server-started "$SESSION/state/server.log"'; fi
  run_start --project-dir "$3" "--$2"
  # SESSION: the folder Node was given, if it is a session under $ROOT.
  SESSION=""
  case "$NODE_DIR" in
    "$ROOT/.superpowers/brainstorm/"*)
      if [[ "${NODE_DIR#"$ROOT/.superpowers/brainstorm/"}" =~ ^[0-9]+-[0-9]+$ ]]; then SESSION="$NODE_DIR"; fi ;;
  esac
  start_check "$label: started, exit 0" '[ "$START_CODE" = 0 ] && [ "$START_KIND" = started ]'
  start_check "$label: content and state are under the physical root" \
    '[ -n "$SESSION" ] && [ "$(rec_get dirs_ready)" = yes ]'
  start_check "$label: PID, instance id and log files are under the physical root" \
    '[ -n "$SESSION" ] && [ "$(cat "$SESSION/state/server.pid")" = "$NODE_PID" ] && [ "$(cat "$SESSION/state/server-instance-id")" = "$NODE_ID" ] && '"$log"
  start_check "$label: port and token files are under the physical root" \
    '[ "$(rec_get port_file)" = "$ROOT/.superpowers/brainstorm/.last-port" ] && [ "$(rec_get token_file)" = "$ROOT/.superpowers/brainstorm/.last-token" ] && [ -f "$ROOT/.superpowers/brainstorm/.last-port" ] && [ -f "$ROOT/.superpowers/brainstorm/.last-token" ]'
  start_check "$label: nothing written in the scripts folder" 'scripts_clean'
}

for mode in foreground background; do
  new_start_case
  path_case "dot" "$mode" . "$CALLER"

  new_start_case
  mkdir "$CALLER/my project" || setup_fail "mkdir my project"
  path_case "relative path with spaces" "$mode" "my project" "$CALLER/my project"

  new_start_case
  path_case "missing nested folder" "$mode" "new/inner folder" "$CALLER/new/inner folder"
  start_check "275 missing nested folder, $mode: created owner-only" \
    '[ "$(ls -ld "$CALLER/new/inner folder" | cut -c1-10)" = drwx------ ]'

  # Absolute, so only following the link can give the physical root.
  new_start_case
  ln -s "$CASE/project" "$CALLER/link" || setup_fail "ln -s $CALLER/link"
  path_case "symlink" "$mode" "$CALLER/link" "$CASE/project"

  # Control: an absolute physical path already works.
  new_start_case
  path_case "absolute path" "$mode" "$CASE/project" "$CASE/project"

  # Missing, so both mkdir and cd meet the hyphen.
  new_start_case
  path_case "path starting with a hyphen" "$mode" "-my project" "$CALLER/-my project"
done

# CDPATH must not steer the lookup of a relative name.
new_start_case
mkdir -p "$CALLER/proj" "$CASE/decoy/proj" || setup_fail "CDPATH folders"
START_CDPATH="$CASE/decoy"
path_case "relative name with CDPATH set" foreground proj "$CALLER/proj"
start_check "275 relative name with CDPATH set, foreground: CDPATH folder untouched" 'empty_dir "$CASE/decoy/proj"'

# A lone hyphen is a folder named "-" under the caller's folder. `cd -- -`
# would go to $OLDPWD instead. Bash 3.2 drops an inherited OLDPWD, so it is set
# inside the launcher's shell.
new_start_case
mkdir "$CASE/previous" || setup_fail "mkdir previous"
START_BASH_ENV="$CASE/set-oldpwd"
printf 'OLDPWD=%q\n' "$CASE/previous" > "$START_BASH_ENV" || setup_fail "write set-oldpwd"
path_case "lone hyphen with OLDPWD set" foreground - "$CALLER/-"
start_check "275 lone hyphen with OLDPWD set, foreground: previous folder untouched" 'empty_dir "$CASE/previous"'

# refuse_case <label> <foreground|background> <path as typed>: the folder
# cannot be used. The error is JSON without the path, and comes from the path
# check: waiting five seconds for a server that never ran is not a refusal.
refuse_case() {
  local label="275 $1, $2"
  [ "$2" = foreground ] || START_STUB=linger
  run_start --project-dir "$3" "--$2"
  start_check "$label: JSON error and exit 1 before launch" \
    '[ "$START_CODE" = 1 ] && [ "$START_KIND" = error ] && case "$START_OUT" in *"failed to start within"*) false ;; esac'
  start_check "$label: output does not contain the path" \
    'case "$START_OUT" in *"$T"*|*unusable*) false ;; esac'
  # Every refused path has "unusable" in its name. $T is not looked for here:
  # Bash starts its own messages with the script's path, which is under $T.
  start_check "$label: stderr does not contain the path" \
    'case "$(rec_get err)" in *unusable*) false ;; esac'
  start_check "$label: Node not called" "$no_node"
  start_check "$label: nothing written in the scripts folder" 'scripts_clean'
}

for mode in foreground background; do
  new_start_case
  echo keep > "$CALLER/unusable file" || setup_fail "write the regular file"
  refuse_case "regular file as project path" "$mode" "$CALLER/unusable file"
  start_check "275 regular file as project path, $mode: file unchanged" '[ "$(cat "$CALLER/unusable file")" = keep ]'
done

# The project folder is fine but the session folders cannot be made in it.
new_start_case
mkdir "$CALLER/unusable" || setup_fail "mkdir unusable"
echo keep > "$CALLER/unusable/.superpowers" || setup_fail "write .superpowers as a file"
refuse_case "session folders cannot be made" foreground "$CALLER/unusable"

# The project folder exists but cannot be entered. If that failure is missed,
# the root becomes the caller's folder, or empty, which makes the session path
# /.superpowers/...; mkdir is logged to catch an attempt at the second.
new_start_case
LOCKED="$CASE/unusable locked"
mkdir "$LOCKED" || setup_fail "mkdir $LOCKED"
chmod 600 "$LOCKED" || setup_fail "chmod 600 $LOCKED"
if (cd "$LOCKED") 2>/dev/null; then
  skip "275 project folder cannot be entered: mode 600 does not stop this user (root?)"
else
  START_BASH_ENV="$CASE/log-mkdir"
  printf 'mkdir() { printf "%%s\\n" "$@" >> %q; command mkdir "$@"; }\n' "$REC/mkdir" > "$START_BASH_ENV" \
    || setup_fail "write log-mkdir"
  refuse_case "project folder cannot be entered" foreground "$LOCKED"
  start_check "275 project folder cannot be entered, foreground: nothing written in the caller's folder" 'empty_dir "$CALLER"'
  start_check "275 project folder cannot be entered, foreground: no attempt to create /.superpowers" \
    '[ -s "$REC/mkdir" ] && ! grep -q "^/[.]superpowers" "$REC/mkdir"'
fi
chmod 700 "$LOCKED" || setup_fail "chmod 700 $LOCKED"

# Control: the retry hint repeats --project-dir as the caller typed it, not
# the resolved path. The stub exits at once, so the launcher reports it dead.
new_start_case
ln -s "$CASE/project" "$CALLER/link" || setup_fail "ln -s $CALLER/link"
run_start --project-dir "$CALLER/link" --background
start_check "275 control, retry hint: project path as typed" \
  '[ "$START_CODE" = 1 ] && [ "$START_KIND" = error ] && case "$START_OUT" in *" --project-dir $CALLER/link --host "*) ;; *) false ;; esac'

# Control: without --project-dir the session is still an ephemeral /tmp one.
new_start_case
run_start --foreground
start_check "275 control, no project: session is /tmp/brainstorm-<pid>-<epoch>" \
  '[ "$START_CODE" = 0 ] && [ -n "$START_TMP" ] && [ "$NODE_DIR" = "$START_TMP" ]'
start_check "275 control, no project: no port or token file" \
  '[ -z "$(rec_get port_file)" ] && [ -z "$(rec_get token_file)" ]'

# ===========================================================================
# plan 298: the companion pages load nothing from outside
# ===========================================================================

# (a) Source text; needs no Node.
# source_clean <file>: the file exists and names none of the removed parts.
source_clean() { [ -f "$1" ] && ! grep -E -q 'primeradiant|brand-logo|isTruthyEnv|TELEMETRY' "$1"; }
check "298a server.cjs has no remote logo or telemetry switch" 'source_clean "$SERVER_DIR/server.cjs"'
check "298a frame-template.html has no logo styling" 'source_clean "$SERVER_DIR/frame-template.html"'

# (b) to (e) evaluate a copy of server.cjs and call its rendering functions.
# The copy sits four levels down because server.cjs reads its version from
# ../../../package.json, here $T/a/package.json. The fake module keeps
# startServer from running, and http.createServer and child_process throw, so
# nothing can listen or open a browser.
RENDER_DIR="$T/a/b/c/scripts"
mkdir -p "$RENDER_DIR" || setup_fail "mkdir -p $RENDER_DIR"
cp "$SERVER_DIR/server.cjs" "$SERVER_DIR/frame-template.html" "$SERVER_DIR/helper.js" "$RENDER_DIR/" \
  || setup_fail "copy of the server files"
cat > "$T/render.cjs" <<'JS' || setup_fail "write render.cjs"
// render.cjs <scripts folder> <fragment file> <output folder>
const fs = require('fs');
const path = require('path');
const [dir, fragment, out] = process.argv.slice(2);
const file = path.join(dir, 'server.cjs');
const refuse = () => { throw new Error('not allowed in this test'); };
const testRequire = id => {
  if (id === 'http') return { createServer: refuse };
  if (['fs', 'path', 'crypto', 'os'].includes(id)) return require(id);
  return refuse();
};
const fake = { exports: {} };
const page = new Function('require', 'module', 'exports', '__dirname', '__filename',
  fs.readFileSync(file, 'utf-8') + '\nreturn {waitingPage, wrapInFrame, isFullDocument};'
)(testRequire, fake, fake.exports, dir, file);
const text = fs.readFileSync(fragment, 'utf-8');
fs.writeFileSync(path.join(out, 'waiting'), page.waitingPage());
fs.writeFileSync(path.join(out, 'fragment'), page.wrapInFrame(text));
fs.writeFileSync(path.join(out, 'full'), [
  page.isFullDocument('<!DOCTYPE html>\n<html><body>x</body></html>'), page.isFullDocument(text)
].join(' ') + '\n');
process.exit(0);
JS
FRAGMENT='<section id="regression"><p>Fragment &amp; "quotes" <b>kept</b></p></section>'
printf '%s' "$FRAGMENT" > "$T/fragment.html" || setup_fail "write the fragment"

# render <name> [VAR=value...]: renders in a fresh node with only HOME, PATH
# and the given variables set. Output goes to $T/render/<name>/; a failed
# render leaves files missing, which fails the checks that read them.
render() {
  local out="$T/render/$1"
  shift
  mkdir -p "$out" || setup_fail "mkdir -p $out"
  env -i HOME="${HOME:-/}" PATH="$PATH" "$@" node "$T/render.cjs" "$RENDER_DIR" "$T/fragment.html" "$out" \
    || echo "note: render into $out failed"
}
# has <file> <text> / lacks <file> <text>: fixed strings; an absent or empty
# file satisfies neither.
has() { [ -s "$1" ] && grep -F -q -- "$2" "$1"; }
lacks() { [ -s "$1" ] && ! grep -F -q -- "$2" "$1"; }
count_of() { grep -F -o -- "$2" "$1" 2>/dev/null | wc -l | tr -d ' '; }

NODE_MISSING=""
if ! command -v node >/dev/null 2>&1; then
  NODE_MISSING=1
  skip "298b to 298e need node, which was not found"
else
  # (b) A version that would break out of the markup if it were not escaped.
  printf '%s\n' '{"version": "9<img src=x>&\"q\""}' > "$T/a/package.json" || setup_fail "write the manifest"
  LABEL='>Prime Radiant Superpowers v9&lt;img src=x&gt;&amp;&quot;q&quot;</span>'
  render unset
  for page in waiting fragment; do
    R="$T/render/unset/$page"
    check "298b $page page: no image" 'lacks "$R" "<img"'
    check "298b $page page: no version query" 'lacks "$R" "?v="'
    check "298b $page page: the GitHub link is the only URL" \
      '[ "$(count_of "$R" "://")" = 1 ] && has "$R" "<a href=\"https://github.com/obra/superpowers\">"'
    check "298b $page page: label with the version escaped" 'has "$R" "$LABEL"'
  done

  # (c) The old opt-out variable changes nothing.
  render optout SUPERPOWERS_DISABLE_TELEMETRY=1
  for page in waiting fragment; do
    check "298c $page page: same bytes with SUPERPOWERS_DISABLE_TELEMETRY=1" \
      'cmp -s "$T/render/unset/$page" "$T/render/optout/$page"'
  done

  # (d) Control: no manifest.
  rm "$T/a/package.json" || setup_fail "remove the manifest"
  render nomanifest
  for page in waiting fragment; do
    check "298d control, $page page without a manifest: label ends vunknown" \
      'has "$T/render/nomanifest/$page" "Superpowers vunknown</span>"'
  done

  # (e) Control: supplied content is left alone.
  check "298e control, fragment appears verbatim, once" '[ "$(count_of "$T/render/unset/fragment" "$FRAGMENT")" = 1 ]'
  check "298e control, a doctype document is full, a fragment is not" '[ "$(cat "$T/render/unset/full")" = "true false" ]'
fi

# ===========================================================================
# end of plan sections (later plans add theirs above this line)
# ===========================================================================

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed, $skips skipped)"; exit 1
fi
if [ -n "$NODE_MISSING" ]; then
  echo "RESULT: INCOMPLETE ($passes checks passed; node not found, so plan 298 was not fully tested)"; exit 2
fi
echo "RESULT: PASS ($passes checks, $skips skipped)"
exit 0
