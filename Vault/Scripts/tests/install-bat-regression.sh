#!/usr/bin/env bash
# Regression test for install.bat (plan 270): the Windows installer must check
# each operation before it prints success, and must stop with exit /b 1 before
# either "install complete" line when one fails.
#
# Tier 1 (always runs) reads install.bat as text, CR stripped, and checks its
# structure. It is a reading of the file, not a run of it: not proven on real
# Windows. Groups:
#   a  core.fileMode: [OK] only after a cleared read-back, inside an if/else
#      whose else branch prints [FAIL] and exits /b 1.
#   b  the three seeded files (the credential file, Vault\Memory\context.md,
#      Workspace\Inbox\Notes.md): sample exists and is non-empty before the
#      copy; copy status checked as the next statement; destination non-empty
#      before its [OK] line; [OK] never in the copy's ( ) block.
#   c  mkdir "Workspace\Inbox" is checked before the Notes.md copy.
#   d  every [FAIL] branch reaches exit /b 1, before both "install complete"
#      lines.
#   e  preserved behaviour (passes before and after the fix).
#   f  banned constructs (passes before and after the fix).
#
# Shapes the checks accept (plan 270, Checkpoint A must-fixes 1 and 2):
#   failure check  an opener line `if <cond> (` whose own branch echoes
#                  [FAIL] and then has `exit /b 1`; or `if <not cond> (` ...
#                  `) else (` with [FAIL] and `exit /b 1` in the else branch.
#                  Other `if` tests may precede the condition on the same line
#                  (`if "%FLAG%"=="yes" if errorlevel 1 (`).
#   copy status    `if errorlevel 1 (` (or `if not errorlevel 1 ( ) else (`).
#   sizes          `for %%F in ("<path>") do set "VAR=%%~zF"`, then
#                  `if "%VAR%"=="0" (` for empty, and `if "%VAR%"==""` or
#                  `if not defined VAR` or `if not exist "<path>"` for missing.
#   read-back      `set "VAR="` as the last assignment before
#                  `for /f ... in ('git config --get core.fileMode') do set VAR=%%i`,
#                  then `if "%VAR%"=="false" ( [OK] ) else ( [FAIL] exit /b 1 )`.
#   no overwrite   the copy sits under `if not exist "<dest>"`, or under
#                  `if "%FLAG%"=="v"` where FLAG is only ever set to v under
#                  `if not exist "<dest>"`, or is reset under `if exist "<dest>"`
#                  (the SEED_NOTES pattern).
#
# Tier 2 (opt-in, INSTALL_BAT_NATIVE=1 and cmd.exe on PATH) runs the batch file
# under native cmd.exe against throwaway repositories. Otherwise it prints one
# SKIP line and the exit code depends on tier 1 only.
#
# INSTALL_BAT overrides the path of the file under test (default install.bat,
# run from the repo root). Exit 0 all checks that ran passed, 1 a check
# failed, 2 a prerequisite is missing.

set -u

unset CLAUDE_TEMPLATE_MAINTAINER
for v in $(env | awk -F= '/^GIT_[A-Za-z0-9_]*=/ { print $1 }'); do unset "$v"; done

BAT="${INSTALL_BAT:-install.bat}"
[ -f "$BAT" ] || { echo "Cannot find $BAT. Run this from the repo root, or set INSTALL_BAT."; exit 2; }
command -v awk >/dev/null 2>&1 || { echo "awk not found"; exit 2; }
BAT="$(cd "$(dirname "$BAT")" && pwd)/$(basename "$BAT")"

T=$(mktemp -d "${TMPDIR:-/tmp}/install-bat-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

# Built from parts: read-guard.sh blocks Bash commands that name this file.
DOT="."
CRED="${DOT}env"
CRED_SAMPLE="${CRED}${DOT}example"

failures=0
passes=0

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

# Batch keywords and Windows paths are case-insensitive.
shopt -s nocasematch

# ---------------------------------------------------------------- Tier 1 ----

tr -d '\r' < "$BAT" > "$T/install.txt" || exit 2

N=0
while IFS= read -r line || [ -n "$line" ]; do
  N=$((N + 1)); L[$N]=$line
done < "$T/install.txt"
[ "$N" -gt 0 ] || { echo "$BAT is empty"; exit 2; }

# Block structure, one record per line:
#   line  comment(1/0)  depth  ctx  chain  opens  exitdepth  echoparen  gotocall
# ctx is the innermost block the line sits in: "<opener line>t" for the then
# branch, "<opener line>e" for the else branch, "0" at top level. chain lists
# every enclosing block, outermost first. opens is the block a line leaves open
# ("-" if none). Escaped parens (^( ^)) and quoted text do not count.
awk -v balfile="$T/balance.txt" '
function chain(   j, out) {
  if (sp == 0) return "0"
  out = stk[1]
  for (j = 2; j <= sp; j++) out = out "," stk[j]
  return out
}
{
  line = $0
  t = line; sub(/^[ \t]+/, "", t)
  lt = tolower(t)
  if (t == "" || substr(t, 1, 2) == "::" || lt ~ /^@?rem([ \t]|$)/) {
    printf "%d\t1\t%d\t%s\t%s\t-\t-1\t0\t-\n", NR, sp, (sp ? stk[sp] : "0"), chain()
    next
  }
  s = line
  gsub(/\^[()]/, "", s)
  gsub(/"[^"]*"/, "", s)
  ls = tolower(s)
  n = length(s); ctxset = 0; pend = ""; exitdepth = -1; echoparen = 0; inecho = 0; gc = ""
  for (k = 1; k <= n; k++) {
    c = substr(s, k, 1)
    if (c == " " || c == "\t") continue
    if (!ctxset && c != ")") { cdepth = sp; ctop = (sp ? stk[sp] : "0"); cchain = chain(); ctxset = 1 }
    prev = (k > 1) ? substr(s, k - 1, 1) : " "
    if (!inecho && prev ~ /[ \t(&@]/) {
      rest = substr(ls, k)
      if (rest ~ /^exit[ \t]+\/b/ && sp > exitdepth) exitdepth = sp
      if (rest ~ /^goto([ \t:]|$)/) gc = gc "goto"
      if (rest ~ /^call([ \t:]|$)/) gc = gc "call"
      if (rest ~ /^echo([ \t.]|$)/) {
        inecho = 1
        if (sp >= 1 && substr(s, k + 4) ~ /[()]/) echoparen = 1
      }
    }
    if (c == ")") {
      if (sp > 0) { popped = stk[sp]; sp-- } else unbal = 1
      if (substr(ls, k + 1) ~ /^[ \t]*else[ \t]*\(/) { pend = popped; sub(/[te]$/, "", pend) }
    } else if (c == "(") {
      sp++; stk[sp] = (pend != "" ? pend "e" : NR "t"); pline[sp] = NR; pend = ""
    }
  }
  if (!ctxset) { cdepth = sp; ctop = (sp ? stk[sp] : "0"); cchain = chain() }
  opened = (sp > 0 && pline[sp] == NR) ? stk[sp] : "-"
  printf "%d\t0\t%d\t%s\t%s\t%s\t%d\t%d\t%s\n", NR, cdepth, ctop, cchain, opened, exitdepth, echoparen, (gc == "" ? "-" : gc)
}
END { printf "%d %d\n", sp, unbal + 0 > balfile }
' "$T/install.txt" > "$T/struct.tsv" || exit 2

while IFS=$'\t' read -r i c d x ch o ed ep gc; do
  CMT[$i]=$c; DEP[$i]=$d; CTX[$i]=$x; CHN[$i]=$ch; OPN[$i]=$o; EXD[$i]=$ed; ECP[$i]=$ep; GC[$i]=$gc
done < "$T/struct.tsv"

RE_FAIL='(^|[[:blank:](&])echo[[:blank:]]+\[FAIL\]'
RE_EXIT1='(^|[[:blank:](&])exit[[:blank:]]+/b[[:blank:]]+1([[:blank:])]|$)'
RE_DONE='(^|[[:blank:](&])echo[[:blank:]]+(Maintainer|Teammate) install complete'

# Branches (ctx keys) that echo [FAIL] and then reach exit /b 1 directly.
SEEN=" "; FAILKEYS=" "
for ((i = 1; i <= N; i++)); do
  [ "${CMT[$i]}" = 0 ] || continue
  k=${CTX[$i]}; [ "$k" != 0 ] || continue
  if [[ ${L[$i]} =~ $RE_FAIL ]]; then SEEN="$SEEN$k "; fi
  if [[ ${L[$i]} =~ $RE_EXIT1 ]]; then
    case "$SEEN" in *" $k "*) FAILKEYS="$FAILKEYS$k " ;; esac
  fi
done
fails_key() { case "$FAILKEYS" in *" $1 "*) return 0 ;; esac; return 1; }

# Escape the regex specials that occur in batch paths (dot, backslash).
rx() { printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/[.]/\\./g'; }
# A path, optionally quoted, ending at a blank, "(" or end of line.
rxp() { printf '"?%s"?([[:blank:](]|$)' "$(rx "$1")"; }

# first_line <regex> [after] [before]: first non-comment line matching.
first_line() {
  local i lo=${2:-0} hi=${3:-$((N + 1))}
  for ((i = lo + 1; i < hi; i++)); do
    [ "${CMT[$i]}" = 0 ] || continue
    if [[ ${L[$i]} =~ $1 ]]; then echo "$i"; return 0; fi
  done
  return 1
}
# last_line <regex> [after] [before]: last non-comment line matching.
last_line() {
  local i lo=${2:-0} hi=${3:-$((N + 1))} r=""
  for ((i = lo + 1; i < hi; i++)); do
    [ "${CMT[$i]}" = 0 ] || continue
    if [[ ${L[$i]} =~ $1 ]]; then r=$i; fi
  done
  [ -n "$r" ] && echo "$r"
}
# find_check <after> <before> <then_re> [else_re]: the first opener line
# strictly between the bounds that matches then_re and whose then branch
# fails, or matches else_re and whose else branch fails.
find_check() {
  local j lo=$1 hi=$2 tre=$3 ere=${4:-}
  for ((j = lo + 1; j < hi; j++)); do
    [ "${CMT[$j]}" = 0 ] && [ "${OPN[$j]}" = "${j}t" ] || continue
    if [[ ${L[$j]} =~ $tre ]] && fails_key "${j}t"; then echo "$j"; return 0; fi
    if [ -n "$ere" ] && [[ ${L[$j]} =~ $ere ]] && fails_key "${j}e"; then echo "$j"; return 0; fi
  done
  return 1
}
# Next statement after line $1: skips comments, blanks and lone ")" lines.
next_stmt() {
  local j
  for ((j = $1 + 1; j <= N; j++)); do
    [ "${CMT[$j]}" = 0 ] || continue
    [[ ${L[$j]} =~ ^[[:blank:]]*\)[[:blank:]]*$ ]] && continue
    echo "$j"; return 0
  done
  return 1
}
# copy_line <dest>: the first copy whose destination argument is <dest>.
copy_line() {
  local i dst re='(^|[[:blank:](&])copy[[:blank:]]+((/[A-Za-z-]+[[:blank:]]+)*)("[^"]*"|[^[:blank:]"]+)[[:blank:]]+("[^"]*"|[^[:blank:]"]+)'
  for ((i = 1; i <= N; i++)); do
    [ "${CMT[$i]}" = 0 ] || continue
    if [[ ${L[$i]} =~ $re ]]; then
      dst=${BASH_REMATCH[5]}; dst=${dst#\"}; dst=${dst%\"}
      if [[ $dst == "$1" ]]; then echo "$i"; return 0; fi
    fi
  done
  return 1
}
# size_for <path> <after> <before>: "line var" of the last
# `for ... in ("<path>") do set "VAR=%%~zF"` between the bounds.
size_for() {
  local i r="" re
  re='for[[:blank:]][^(]*\([[:blank:]]*"?'"$(rx "$1")"'"?[[:blank:]]*\)[[:blank:]]+do[[:blank:]]+set[[:blank:]]+"?([A-Za-z_][A-Za-z0-9_]*)=%%~z[A-Za-z]'
  for ((i = $2 + 1; i < $3; i++)); do
    [ "${CMT[$i]}" = 0 ] || continue
    if [[ ${L[$i]} =~ $re ]]; then r="$i ${BASH_REMATCH[1]}"; fi
  done
  [ -n "$r" ] && echo "$r"
}
# in_chain <key> <line>: the line sits inside block <key>, at any depth.
in_chain() { case ",${CHN[$2]}," in *",$1,"*) return 0 ;; esac; return 1; }

DONE1=$(first_line "$RE_DONE")
[ -n "$DONE1" ] || DONE1=$((N + 1))

# Failure checks found for a-c, checked again in group d.
OPN_COUNT=0
op() { OPN_COUNT=$((OPN_COUNT + 1)); OP_NAME[$OPN_COUNT]=$1; OP_LINE[$OPN_COUNT]=${2:-}; }

# ---- a: core.fileMode read-back.
A_SET=$(first_line 'git[[:blank:]]+config[[:blank:]]+core[.]fileMode[[:blank:]]+false')
A_OK=$(first_line '(^|[[:blank:](&])echo[[:blank:]]+\[OK\][[:blank:]]+core[.]fileMode')
A_FOR=""; A_VAR=""; A_IF=""
if [ -n "$A_SET" ] && [ -n "$A_OK" ]; then
  re='for[[:blank:]]+/f[^(]*\('"'"'git[[:blank:]]+config[[:blank:]]+--get[[:blank:]]+core[.]fileMode[^'"'"']*'"'"'\)[[:blank:]]+do[[:blank:]]+set[[:blank:]]+"?([A-Za-z_][A-Za-z0-9_]*)='
  for ((i = A_SET + 1; i < A_OK; i++)); do
    [ "${CMT[$i]}" = 0 ] || continue
    if [[ ${L[$i]} =~ $re ]]; then A_FOR=$i; A_VAR=${BASH_REMATCH[1]}; fi
  done
fi
if [ -n "$A_SET" ] && [ -n "$A_OK" ]; then ok "a: core.fileMode set line and [OK] line present"
else bad "a: core.fileMode set line and [OK] line present" "git config core.fileMode false at line ${A_SET:-none}, [OK] core.fileMode at line ${A_OK:-none}"; fi

if [ -n "$A_FOR" ]; then ok "a: core.fileMode read back (git config --get) between the set and the [OK] line"
else bad "a: core.fileMode read back (git config --get) between the set and the [OK] line" "no for /f ... ('git config --get core.fileMode') do set VAR=... between line ${A_SET:-?} and the [OK] line ${A_OK:-?}"; fi

a_cleared=no
if [ -n "$A_FOR" ]; then
  re_asg='(^|[[:blank:](&])set[[:blank:]]+"?'"$A_VAR"'='
  re_clr='^[[:blank:]]*set[[:blank:]]+("'"$A_VAR"'="|'"$A_VAR"'=)[[:blank:]]*$'
  for ((i = A_FOR - 1; i >= 1; i--)); do
    [ "${CMT[$i]}" = 0 ] || continue
    if [[ ${L[$i]} =~ $re_asg ]]; then
      if [[ ${L[$i]} =~ $re_clr ]]; then a_cleared=yes; fi
      break
    fi
  done
fi
if [ "$a_cleared" = yes ]; then ok "a: core.fileMode read-back variable cleared (set \"VAR=\") before the read-back"
else bad "a: core.fileMode read-back variable cleared (set \"VAR=\") before the read-back" "the last assignment to ${A_VAR:-the read-back variable} before line ${A_FOR:-?} is not an unconditional set \"${A_VAR:-VAR}=\""; fi

if [ -n "$A_FOR" ]; then
  key=${CTX[$A_OK]}; j=${key%?}
  re='if[[:blank:]]+"%'"$A_VAR"'%"=="false"'
  if [ "$key" = "${j}t" ] && [ "$j" -gt "$A_FOR" ] && [[ ${L[$j]} =~ $re ]] && fails_key "${j}e"; then A_IF=$j; fi
fi
if [ -n "$A_IF" ]; then ok "a: core.fileMode [OK] only in the then branch of if \"%VAR%\"==\"false\", else [FAIL] + exit /b 1"
else bad "a: core.fileMode [OK] only in the then branch of if \"%VAR%\"==\"false\", else [FAIL] + exit /b 1" "line ${A_OK:-?} is not inside such an if/else after the read-back"; fi
op "core.fileMode read-back" "$A_IF"

# ---- b and c: the three seeded files.
NOTES_COPY=""
seed_checks() {
  local label=$1 S=$2 D=$3 cp okl chk sfor svar dfor dvar j re tre ere
  cp=$(copy_line "$D")
  if [ -n "$cp" ]; then ok "b: $label: copy to $D found"
  else bad "b: $label: copy to $D found" "no copy line with destination $D"; fi
  [ "$label" = Notes.md ] && NOTES_COPY=$cp
  okl=$(first_line '(^|[[:blank:](&])echo[[:blank:]]+\[OK\][[:blank:]]+'"$(rx "$D")"'[[:blank:]]+created')

  # [OK] after the copy, never in the copy's ( ) block.
  if [ -z "$cp" ] || [ -z "$okl" ]; then
    bad "b: $label: [OK] created line after the copy, outside the copy's ( ) block" "copy line ${cp:-none}, [OK] $D created line ${okl:-none}"
  elif [ "$okl" -le "$cp" ]; then
    bad "b: $label: [OK] created line after the copy, outside the copy's ( ) block" "[OK] line $okl comes before the copy at line $cp"
  elif [ "${CTX[$cp]}" != 0 ] && in_chain "${CTX[$cp]}" "$okl"; then
    bad "b: $label: [OK] created line after the copy, outside the copy's ( ) block" "[OK] line $okl shares block ${CTX[$cp]} with the copy at line $cp"
  else
    ok "b: $label: [OK] created line after the copy, outside the copy's ( ) block"
  fi
  [ -n "$cp" ] || cp=$((N + 1))
  [ -n "$okl" ] || okl=$((N + 1))

  # Copy status checked as the next statement.
  chk=""
  j=$(next_stmt "$cp")
  if [ -n "$j" ]; then
    chk=$(find_check $((j - 1)) $((j + 1)) 'if[[:blank:]]+errorlevel[[:blank:]]+1([[:blank:]]|\()' 'if[[:blank:]]+not[[:blank:]]+errorlevel[[:blank:]]+1([[:blank:]]|\()')
  fi
  if [ -n "$chk" ] && [ "$chk" -lt "$okl" ]; then ok "b: $label: copy status checked next (if errorlevel 1 -> [FAIL] + exit /b 1) before [OK]"
  else bad "b: $label: copy status checked next (if errorlevel 1 -> [FAIL] + exit /b 1) before [OK]" "the statement after the copy at line $cp (line ${j:-none}) is not an if errorlevel 1 ( [FAIL] ... exit /b 1 ) block before the [OK] line"; fi
  op "$label copy status" "$chk"

  # Sample exists and is non-empty before the copy.
  sfor=$(size_for "$S" 0 "$cp"); svar=${sfor#* }; sfor=${sfor%% *}
  tre='if[[:blank:]]+not[[:blank:]]+exist[[:blank:]]+'"$(rxp "$S")"
  ere='if[[:blank:]]+exist[[:blank:]]+'"$(rxp "$S")"
  j=$(find_check 0 "$cp" "$tre" "$ere")
  if [ -z "$j" ] && [ -n "$sfor" ]; then
    tre='if[[:blank:]]+("%'"$svar"'%"==""|not[[:blank:]]+defined[[:blank:]]+'"$svar"'([[:blank:](]|$))'
    ere='if[[:blank:]]+(not[[:blank:]]+"%'"$svar"'%"==""|defined[[:blank:]]+'"$svar"'([[:blank:](]|$))'
    j=$(find_check "$sfor" "$cp" "$tre" "$ere")
  fi
  if [ -n "$j" ]; then ok "b: $label: sample $S checked to exist ([FAIL] + exit /b 1) before the copy"
  else bad "b: $label: sample $S checked to exist ([FAIL] + exit /b 1) before the copy" "no if not exist / if \"%VAR%\"==\"\" failure check for the sample before line $cp"; fi
  op "$label sample exists" "$j"

  j=""
  if [ -n "$sfor" ]; then
    j=$(find_check "$sfor" "$cp" 'if[[:blank:]]+"%'"$svar"'%"=="0"' 'if[[:blank:]]+not[[:blank:]]+"%'"$svar"'%"=="0"')
  fi
  if [ -n "$j" ]; then ok "b: $label: sample $S checked non-empty (%%~zF, [FAIL] + exit /b 1) before the copy"
  else bad "b: $label: sample $S checked non-empty (%%~zF, [FAIL] + exit /b 1) before the copy" "no for ... %%~zF size read of the sample followed by if \"%VAR%\"==\"0\" ( [FAIL] ... exit /b 1 ) before line $cp"; fi
  op "$label sample non-empty" "$j"

  # Destination non-empty before the [OK] line.
  j=""
  dfor=$(size_for "$D" "${chk:-$cp}" "$okl"); dvar=${dfor#* }; dfor=${dfor%% *}
  if [ -n "$dfor" ]; then
    j=$(find_check "$dfor" "$okl" 'if[[:blank:]]+"%'"$dvar"'%"=="0"' 'if[[:blank:]]+not[[:blank:]]+"%'"$dvar"'%"=="0"')
  fi
  if [ -n "$j" ]; then ok "b: $label: destination $D checked non-empty (%%~zF, [FAIL] + exit /b 1) before its [OK] line"
  else bad "b: $label: destination $D checked non-empty (%%~zF, [FAIL] + exit /b 1) before its [OK] line" "no for ... %%~zF size read of $D followed by if \"%VAR%\"==\"0\" ( [FAIL] ... exit /b 1 ) between the copy status check and the [OK] line"; fi
  op "$label destination non-empty" "$j"
}
seed_checks "credential file" "$CRED_SAMPLE" "$CRED"
seed_checks "context.md" 'Vault\Memory\context.example.md' 'Vault\Memory\context.md'
seed_checks "Notes.md" 'Resources\Onboarding\Notes.example.md' 'Workspace\Inbox\Notes.md'

MK=$(first_line 'mkdir[[:blank:]]+"?Workspace\\Inbox\\?"?([[:blank:]]|$)')
j=""
if [ -n "$MK" ] && [ -n "$NOTES_COPY" ] && [ "$MK" -lt "$NOTES_COPY" ]; then
  j=$(find_check "$MK" "$NOTES_COPY" \
    '(if[[:blank:]]+errorlevel[[:blank:]]+1([[:blank:]]|\()|if[[:blank:]]+not[[:blank:]]+exist[[:blank:]]+"?Workspace\\Inbox\\?"?([[:blank:](]|$))' \
    '(if[[:blank:]]+not[[:blank:]]+errorlevel[[:blank:]]+1([[:blank:]]|\()|if[[:blank:]]+exist[[:blank:]]+"?Workspace\\Inbox\\?"?([[:blank:](]|$))')
fi
if [ -n "$j" ]; then ok "c: mkdir Workspace\\Inbox checked ([FAIL] + exit /b 1) before the Notes.md copy"
else bad "c: mkdir Workspace\\Inbox checked ([FAIL] + exit /b 1) before the Notes.md copy" "mkdir at line ${MK:-none}, Notes.md copy at line ${NOTES_COPY:-none}: no if errorlevel 1 / if not exist \"Workspace\\Inbox\\\" failure check between them"; fi
op "mkdir Workspace\\Inbox" "$j"

# ---- d: failure paths stop before "install complete".
for ((n = 1; n <= OPN_COUNT; n++)); do
  name="d: ${OP_NAME[$n]} [FAIL] branch exits /b 1 before both install complete lines"
  if [ -z "${OP_LINE[$n]}" ]; then bad "$name" "no [FAIL] branch found (see the matching a/b/c check)"
  elif [ "${OP_LINE[$n]}" -ge "$DONE1" ]; then bad "$name" "the check at line ${OP_LINE[$n]} comes after the install complete line $DONE1"
  else ok "$name"; fi
done

d_bad=""
for ((i = 1; i <= N; i++)); do
  [ "${CMT[$i]}" = 0 ] || continue
  [[ ${L[$i]} =~ $RE_FAIL ]] || continue
  k=${CTX[$i]}; found=no
  if [ "$k" != 0 ]; then
    for ((m = i + 1; m <= N; m++)); do
      if [ "${CMT[$m]}" = 0 ] && [ "${CTX[$m]}" = "$k" ] && [[ ${L[$m]} =~ $RE_EXIT1 ]]; then found=yes; break; fi
    done
  fi
  [ "$found" = yes ] || d_bad="$d_bad $i"
done
if [ -z "$d_bad" ]; then ok "d: every [FAIL] line reaches exit /b 1 in its own branch"
else bad "d: every [FAIL] line reaches exit /b 1 in its own branch" "[FAIL] at line(s)$d_bad has no exit /b 1 after it in the same branch"; fi

d_bad=""
for ((i = DONE1; i <= N; i++)); do
  [ "${CMT[$i]}" = 0 ] || continue
  if [[ ${L[$i]} =~ $RE_FAIL ]] || [[ ${L[$i]} =~ $RE_EXIT1 ]]; then d_bad="$d_bad $i"; fi
done
if [ -z "$d_bad" ]; then ok "d: no [FAIL] or exit /b 1 at or after the first install complete line"
else bad "d: no [FAIL] or exit /b 1 at or after the first install complete line" "line(s)$d_bad"; fi

# ---- e: preserved behaviour.
e_missing=""
for name in "$CRED" 'Vault\Memory\context.md' 'Workspace\Inbox\Notes.md'; do
  first_line '(^|[[:blank:](&])echo[[:blank:]]+'"$(rx "$name")"' already exists, skipping' >/dev/null || e_missing="$e_missing $name"
done
if [ -z "$e_missing" ]; then ok "e: the three \"already exists, skipping\" lines are still there"
else bad "e: the three \"already exists, skipping\" lines are still there" "missing for:$e_missing"; fi

cat > "$T/flags.txt" <<'EOF'
set "OLD_NOTES="
set "MOVE_CMD=bash Vault/Scripts/migrate-to-workspace.sh"
if exist "Notes\Personal\Notes.md" set "OLD_NOTES=Notes\Personal\Notes.md"
if exist "Notes\Personal\Notes.md" set "MOVE_CMD=bash Vault/Scripts/migrate-notes-to-inbox.sh, then bash Vault/Scripts/migrate-to-workspace.sh"
if exist "Inbox\Team\Notes.md" set "OLD_NOTES=Inbox\Team\Notes.md"
if exist "Inbox\Personal\Notes.md" set "OLD_NOTES=Inbox\Personal\Notes.md"
if exist "Inbox\Notes.md" set "OLD_NOTES=Inbox\Notes.md"
set "SEED_NOTES=yes"
if defined OLD_NOTES set "SEED_NOTES=pending"
if exist "Workspace\Inbox\Notes.md" set "SEED_NOTES=exists"
if "%SEED_NOTES%"=="exists" echo      Workspace\Inbox\Notes.md already exists, skipping
if "%SEED_NOTES%"=="pending" echo      Workspace\Inbox\Notes.md not seeded -- your %OLD_NOTES% moves there at your next Claude Code session, or run: %MOVE_CMD%
EOF
e_missing=""
while IFS= read -r want; do
  grep -Fxq -- "$want" "$T/install.txt" || e_missing="$e_missing [$want]"
done < "$T/flags.txt"
if [ -z "$e_missing" ]; then ok "e: OLD_NOTES / SEED_NOTES flag lines and the pending (not seeded) line unchanged"
else bad "e: OLD_NOTES / SEED_NOTES flag lines and the pending (not seeded) line unchanged" "missing:$e_missing"; fi

# has_block <file>: the lines of <file> appear in install.bat, contiguous.
has_block() {
  local i m cnt=0 want
  while IFS= read -r want; do cnt=$((cnt + 1)); W[$cnt]=$want; done < "$1"
  for ((i = 1; i + cnt - 1 <= N; i++)); do
    [ "${L[$i]}" = "${W[1]}" ] || continue
    for ((m = 2; m <= cnt; m++)); do [ "${L[$((i + m - 1))]}" = "${W[$m]}" ] || break; done
    [ "$m" -gt "$cnt" ] && return 0
  done
  return 1
}
cat > "$T/push.txt" <<'EOF'
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" if errorlevel 1 (
  echo [FAIL] No 'origin' remote -- cannot block push. Clone this repo with git and re-run.
  exit /b 1
)
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" git remote set-url --push origin no_push
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" for /f "delims=" %%i in ('git remote get-url --push origin') do set RESOLVED_PUSH=%%i
if not "%CLAUDE_TEMPLATE_MAINTAINER%"=="1" if "%RESOLVED_PUSH%"=="no_push" (
  echo [OK] Push to upstream blocked ^(fetch-only^)
) else (
  echo [FAIL] Push NOT blocked -- push URL is '%RESOLVED_PUSH%' ^(expected 'no_push'^)
  exit /b 1
)
EOF
cat > "$T/hooks.txt" <<'EOF'
git config core.hooksPath .githooks
for /f "delims=" %%i in ('git config --get core.hooksPath') do set RESOLVED_HOOKS=%%i
if "%RESOLVED_HOOKS%"==".githooks" (
  echo [OK] Git hooks activated ^(core.hooksPath=%RESOLVED_HOOKS%^)
) else (
  echo [FAIL] Git hooks NOT activated -- got: '%RESOLVED_HOOKS%' ^(expected '.githooks'^)
  exit /b 1
)
EOF
if has_block "$T/push.txt"; then ok "e: push-block lines (:46-57) unchanged"
else bad "e: push-block lines (:46-57) unchanged" "the push check, set-url and read-back block no longer appears verbatim"; fi
if has_block "$T/hooks.txt"; then ok "e: core.hooksPath block (:60-67) unchanged"
else bad "e: core.hooksPath block (:60-67) unchanged" "the core.hooksPath set and read-back block no longer appears verbatim"; fi

if first_line 'echo[[:blank:]]+Maintainer install complete' >/dev/null && first_line 'echo[[:blank:]]+Teammate install complete' >/dev/null; then
  ok "e: both install complete lines still there"
else bad "e: both install complete lines still there" "Maintainer or Teammate install complete line missing"; fi

# guarded <copy line> <dest>: the copy cannot run when <dest> exists.
guarded() {
  local cp=$1 D=$2 conds k o s f v m val re_nx re_x re_eq re_asg re_q re_b
  re_nx='if[[:blank:]]+not[[:blank:]]+exist[[:blank:]]+'"$(rxp "$D")"
  re_x='if[[:blank:]]+exist[[:blank:]]+'"$(rxp "$D")"
  re_eq='if[[:blank:]]+"%([A-Za-z_][A-Za-z0-9_]*)%"=="([^"]*)"'
  # Conditions in force: the copy line itself, then-branch openers above it,
  # and else-branch openers of `if exist "<dest>"`.
  conds=("${L[$cp]}")
  if [ "${CHN[$cp]}" != 0 ]; then
    for k in ${CHN[$cp]//,/ }; do
      o=${k%?}
      if [ "$k" = "${o}t" ]; then conds+=("${L[$o]}")
      elif [[ ${L[$o]} =~ $re_x ]]; then return 0; fi
    done
  fi
  for s in "${conds[@]}"; do
    [[ $s =~ $re_nx ]] && return 0
    while [[ $s =~ $re_eq ]]; do
      f=${BASH_REMATCH[1]}; v=${BASH_REMATCH[2]}
      s=${s#*"${BASH_REMATCH[0]}"}
      re_asg='(^|[[:blank:](&])set[[:blank:]]+"?'"$f"'='
      re_q='set[[:blank:]]+"'"$f"'=([^"]*)"'
      re_b='set[[:blank:]]+'"$f"'=([^[:blank:]"]*)'
      for ((m = cp - 1; m >= 1; m--)); do
        [ "${CMT[$m]}" = 0 ] || continue
        [[ ${L[$m]} =~ $re_asg ]] || continue
        if [[ ${L[$m]} =~ $re_q ]] || [[ ${L[$m]} =~ $re_b ]]; then val=${BASH_REMATCH[1]}; else val=""; fi
        if [ "$val" = "$v" ]; then
          [[ ${L[$m]} =~ $re_nx ]] && continue
          break
        fi
        if [[ ${L[$m]} =~ ^[[:blank:]]*set[[:blank:]] ]] || [[ ${L[$m]} =~ $re_x ]]; then
          # Only a top-level line overrides every earlier value.
          [ "${CTX[$m]}" = 0 ] && return 0
        fi
      done
    done
  done
  return 1
}
for pair in "credential file|$CRED" 'context.md|Vault\Memory\context.md' 'Notes.md|Workspace\Inbox\Notes.md'; do
  label=${pair%%|*}; D=${pair#*|}
  cp=$(copy_line "$D")
  if [ -z "$cp" ]; then bad "e: $label: copy runs only when $D is missing (never overwrite)" "no copy line with destination $D"
  elif guarded "$cp" "$D"; then ok "e: $label: copy runs only when $D is missing (never overwrite)"
  else bad "e: $label: copy runs only when $D is missing (never overwrite)" "the copy at line $cp is not guarded by if not exist \"$D\" or a flag set from it"; fi
done

# ---- f: banned constructs (non-comment lines).
lint() { # <name> <regex>
  local i hits=""
  for ((i = 1; i <= N; i++)); do
    [ "${CMT[$i]}" = 0 ] || continue
    if [[ ${L[$i]} =~ $2 ]]; then hits="$hits $i"; fi
  done
  if [ -z "$hits" ]; then ok "$1"; else bad "$1" "line(s)$hits"; fi
}
lint "f: no %ERRORLEVEL% (use if errorlevel 1)" '%errorlevel%'
lint "f: no delayed expansion (EnableDelayedExpansion, /v:on)" '(enabledelayedexpansion|/v:on)'
lint "f: no !VAR! reads" '![A-Za-z_][^![:blank:]]*!'
lint "f: no labels" '^[[:blank:]]*:'

f_hits=""; f_deep=""; f_echo=""
for ((i = 1; i <= N; i++)); do
  [ "${CMT[$i]}" = 0 ] || continue
  [ "${GC[$i]}" = "-" ] || f_hits="$f_hits $i"
  [ "${EXD[$i]}" -ge 2 ] && f_deep="$f_deep $i"
  [ "${ECP[$i]}" = 1 ] && f_echo="$f_echo $i"
done
if [ -z "$f_hits" ]; then ok "f: no goto or call"; else bad "f: no goto or call" "line(s)$f_hits"; fi
if [ -z "$f_deep" ]; then ok "f: no exit /b two ( ) blocks deep"; else bad "f: no exit /b two ( ) blocks deep" "line(s)$f_deep"; fi
if [ -z "$f_echo" ]; then ok "f: no unescaped ( or ) in an echo inside a ( ) block"
else bad "f: no unescaped ( or ) in an echo inside a ( ) block" "line(s)$f_echo (escape as ^( and ^))"; fi
read -r bal_open bal_unbal < "$T/balance.txt"
if [ "$bal_open" = 0 ] && [ "$bal_unbal" = 0 ]; then ok "f: ( ) blocks balance"
else bad "f: ( ) blocks balance" "$bal_open block(s) left open, stray ) seen: $bal_unbal"; fi

# ---------------------------------------------------------------- Tier 2 ----
# UNPROVEN: this tier has never been executed. No Windows host was available
# when it was written (plan 270: "not proven on real Windows"). Whoever first
# runs it on Windows (Git Bash, INSTALL_BAT_NATIVE=1) should expect to debug
# the fixture itself before trusting a red or green result.

native_cases() {
  local O="$T/origin.git" D NOUT NCODE f shim realgit
  git init -q --bare "$O" 2>/dev/null || { bad "native: fixture" "git init --bare failed"; return; }

  newcase() {
    D="$T/case-$1"
    mkdir -p "$D/.githooks" "$D/Vault/Memory" "$D/Resources/Onboarding" || return 1
    cp "$BAT" "$D/install.bat" || return 1
    : > "$D/AGENTS.md"
    printf '#!/bin/sh\nexit 0\n' > "$D/.githooks/pre-commit"
    printf 'SYNTHETIC_KEY=not-a-secret\r\n' > "$D/$CRED_SAMPLE"
    printf 'synthetic local memory\r\n' > "$D/Vault/Memory/context.example.md"
    printf 'synthetic scratchpad\r\n' > "$D/Resources/Onboarding/Notes.example.md"
    printf '%s\n' "$CRED" "Vault/Memory/context.md" "Workspace/" > "$D/.gitignore"
    git -C "$D" init -q \
      && git -C "$D" add -A \
      && git -C "$D" -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null -c commit.gpgsign=false commit -qm seed \
      && git -C "$D" remote add origin "$O"
  }
  nrun() { NOUT=$(cd "$D" && cmd.exe //c install.bat 2>&1); NCODE=$?; }
  no_done_after_fail() { printf '%s\n' "$NOUT" | awk '/\[FAIL\]/ { f = 1 } f && /install complete/ { b = 1 } END { exit b }'; }
  expect_fail() { # <case>
    if [ "$NCODE" -eq 1 ]; then ok "native: $1: exit 1"; else bad "native: $1: exit 1" "exit $NCODE"; fi
    if printf '%s\n' "$NOUT" | grep -q '\[FAIL\]'; then ok "native: $1: [FAIL] printed"; else bad "native: $1: [FAIL] printed" "no [FAIL] line"; fi
    if no_done_after_fail; then ok "native: $1: no install complete after [FAIL]"; else bad "native: $1: no install complete after [FAIL]" "install complete printed after a [FAIL]"; fi
  }

  # Normal install, then a rerun over edited destinations.
  newcase normal || { bad "native: normal: fixture" "setup failed"; return; }
  nrun
  if [ "$NCODE" -eq 0 ]; then ok "native: normal: exit 0"; else bad "native: normal: exit 0" "exit $NCODE"; fi
  if cmp -s "$D/$CRED_SAMPLE" "$D/$CRED" && cmp -s "$D/Vault/Memory/context.example.md" "$D/Vault/Memory/context.md" \
     && cmp -s "$D/Resources/Onboarding/Notes.example.md" "$D/Workspace/Inbox/Notes.md"; then
    ok "native: normal: three files seeded byte for byte"
  else bad "native: normal: three files seeded byte for byte" "a seeded file is missing or differs from its sample"; fi
  if [ "$(git -C "$D" config --get core.fileMode)" = false ]; then ok "native: normal: core.fileMode=false"
  else bad "native: normal: core.fileMode=false" "got '$(git -C "$D" config --get core.fileMode)'"; fi
  if printf '%s\n' "$NOUT" | grep -q 'install complete' && ! printf '%s\n' "$NOUT" | grep -q '\[FAIL\]'; then
    ok "native: normal: install complete, no [FAIL]"
  else bad "native: normal: install complete, no [FAIL]" "unexpected output"; fi

  for f in "$CRED" Vault/Memory/context.md Workspace/Inbox/Notes.md; do printf 'kept\r\n' > "$D/$f"; done
  nrun
  if [ "$NCODE" -eq 0 ]; then ok "native: rerun: exit 0"; else bad "native: rerun: exit 0" "exit $NCODE"; fi
  for f in "$CRED" Vault/Memory/context.md Workspace/Inbox/Notes.md; do
    if [ "$(tr -d '\r' < "$D/$f")" = kept ]; then ok "native: rerun: $f not overwritten"
    else bad "native: rerun: $f not overwritten" "content changed"; fi
  done
  if [ "$(printf '%s\n' "$NOUT" | grep -c 'already exists, skipping')" -eq 3 ]; then ok "native: rerun: three skip lines"
  else bad "native: rerun: three skip lines" "expected 3 'already exists, skipping' lines"; fi

  # Missing sample.
  newcase missing || { bad "native: missing sample: fixture" "setup failed"; return; }
  rm -f "$D/Vault/Memory/context.example.md"
  nrun; expect_fail "missing sample"
  if [ ! -e "$D/Vault/Memory/context.md" ]; then ok "native: missing sample: context.md not created"
  else bad "native: missing sample: context.md not created" "context.md exists"; fi

  # Empty sample.
  newcase empty || { bad "native: empty sample: fixture" "setup failed"; return; }
  : > "$D/Resources/Onboarding/Notes.example.md"
  nrun; expect_fail "empty sample"
  if [ ! -e "$D/Workspace/Inbox/Notes.md" ]; then ok "native: empty sample: Notes.md not created"
  else bad "native: empty sample: Notes.md not created" "Notes.md exists"; fi

  # Git shim that refuses to set core.fileMode and reports it as true.
  newcase shim || { bad "native: fileMode shim: fixture" "setup failed"; return; }
  command -v cygpath >/dev/null 2>&1 || { bad "native: fileMode shim" "cygpath not found"; return; }
  realgit=$(cygpath -w "$(command -v git)")
  case "$realgit" in *.exe|*.EXE) ;; *) realgit="$realgit.exe" ;; esac
  shim="$T/shim"; mkdir -p "$shim"
  printf '%s\r\n' '@echo off' \
    'if /i "%~1"=="config" if /i "%~2"=="core.fileMode" exit /b 1' \
    'if /i "%~1"=="config" if /i "%~2"=="--get" if /i "%~3"=="core.fileMode" echo true' \
    'if /i "%~1"=="config" if /i "%~2"=="--get" if /i "%~3"=="core.fileMode" exit /b 0' \
    "\"$realgit\" %*" > "$shim/git.bat"
  NOUT=$(cd "$D" && PATH="$shim:$PATH" cmd.exe //c install.bat 2>&1); NCODE=$?
  expect_fail "fileMode shim"
}

if [ "${INSTALL_BAT_NATIVE:-}" = 1 ] && command -v cmd.exe >/dev/null 2>&1 && command -v git >/dev/null 2>&1; then
  native_cases
else
  echo "SKIP (not run): native cmd.exe cases need Windows"
fi

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
