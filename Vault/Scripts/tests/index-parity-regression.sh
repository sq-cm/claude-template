#!/usr/bin/env bash
# Regression test for validate.sh Check 30 (folder indexes list every file):
# Resources/Research/README.md and Vault/Scripts/README.md.
# Extracts the real Check 30 block at run time and runs it against throwaway
# git repos under a temp directory, one repo per case, so no case depends on
# this clone's own files.
#
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

VALIDATOR="${INDEX_PARITY_VALIDATOR:-Vault/Scripts/validate.sh}"
[ -f "$VALIDATOR" ] || { echo "Cannot find $VALIDATOR. Run this from the repo root."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/index-parity-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT
# Stops git finding a repository above $T.
export GIT_CEILING_DIRECTORIES="$T"

# Check 30 is the last check, so its block ends at the summary banner.
awk -v out="$T/check30.sh" '
  /^echo "--- Check 30:/ { s = NR; f = 1 }
  f && /^echo "====/ { e = NR; f = 0 }
  f { print > out }
  END { exit !(s && e > s) }
' "$VALIDATOR" || { echo "Check 30 marker or the summary banner missing in $VALIDATOR"; exit 2; }

cat > "$T/run_check30.sh" <<'SH'
# Stubs for validate.sh's reporting helpers, then the extracted Check 30.
fail() { echo "FAIL: $*"; }
warn() { echo "WARN: $*"; }
pass() { echo "PASS: $*"; }
PROJECT_ROOT="$1"
source "$2"
echo "check30_pass=$check30_pass"
SH

failures=0
passes=0
N=0
D=""
OUT=""

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

# A fresh repo with two briefs and a correct Research index, and three scripts
# (one each in Vault/Scripts/, lib/ and tests/) with a correct Scripts index.
# Files are staged, not committed; the check lists the index.
new_repo() {
  N=$((N + 1))
  D="$T/case$N"
  mkdir -p "$D/Resources/Research" "$D/Vault/Scripts/lib" "$D/Vault/Scripts/tests" || exit 2
  git -C "$D" init -q 2>/dev/null || { echo "git init failed"; exit 2; }
  printf '%s\n' '__pycache__/' > "$D/.gitignore"
  printf '%s\n' '# a' > "$D/Resources/Research/a-brief.md"
  printf '%s\n' '# b' > "$D/Resources/Research/b-brief.md"
  research_index \
    '| `a-brief.md` | active | here | seen |' \
    '| `b-brief.md` | folded | there | seen |'
  printf '%s\n' 'echo run' > "$D/Vault/Scripts/run.sh"
  printf '%s\n' 'x=1' > "$D/Vault/Scripts/lib/util.sh"
  printf '%s\n' 'exit 0' > "$D/Vault/Scripts/tests/run-regression.sh"
  scripts_index '| `run.sh` | Runs. | By hand. |' '| `util.sh` | Helps. | `run.sh` |'
  git -C "$D" add -A || exit 2
}

# research_index ROW...: writes the Research README with the given table rows.
research_index() {
  {
    printf '%s\n' '# Research' '' 'Intro.' ''
    printf '%s\n' '| Brief | Status | Lives now | Evidence |' '|---|---|---|---|'
    printf '%s\n' "$@"
  } > "$D/Resources/Research/README.md"
}

# scripts_index ROW...: writes the Scripts README; the tests table is fixed.
scripts_index() {
  {
    printf '%s\n' '# Scripts' '' '| Script | What it does | Run by |' '|---|---|---|'
    printf '%s\n' "$@"
    printf '%s\n' '' '## Tests' '' '| Test | Guards |' '|---|---|' '| `run-regression.sh` | run.sh |'
  } > "$D/Vault/Scripts/README.md"
}

run() { OUT=$(bash "$T/run_check30.sh" "$D" "$T/check30.sh" 2>&1); }

has() {
  case "$OUT" in *"$2"*) ok "$1" ;; *) bad "$1" "output lacks '$2': $(printf '%s' "$OUT" | tr '\n' '|')" ;; esac
}
clean() {
  case "$OUT" in
    *"check30_pass=true"*) case "$OUT" in *"FAIL:"*) bad "$1" "unexpected FAIL: $(printf '%s' "$OUT" | tr '\n' '|')" ;; *) ok "$1" ;; esac ;;
    *) bad "$1" "Check 30 did not pass: $(printf '%s' "$OUT" | tr '\n' '|')" ;;
  esac
}

new_repo
run
clean "control: both indexes correct passes"

new_repo
research_index '| `a-brief.md` | active | here | seen |'
run
has "brief missing from the Research table fails" "FAIL: Resources/Research/README.md has no row for b-brief.md"

new_repo
printf '%s\n' '# c' > "$D/Resources/Research/c-brief.md"
run
has "untracked new brief missing from the table fails" "FAIL: Resources/Research/README.md has no row for c-brief.md"

new_repo
research_index \
  '| `a-brief.md` | active | here | seen |' \
  '| `b-brief.md` | folded | there | seen |' \
  '| `gone-brief.md` | unknown | nowhere | none |'
run
has "Research row for a file that does not exist fails" "FAIL: Resources/Research/README.md:9 names gone-brief.md, which is not a brief in Resources/Research/"

new_repo
research_index \
  '| `a-brief.md` | active | here | seen |' \
  '| `b-brief.md` | folded | there | seen |' \
  '| `a-brief.md` | candidate | again | seen |'
run
has "brief listed twice fails" "FAIL: Resources/Research/README.md lists a-brief.md more than once"

new_repo
research_index \
  '| `a-brief.md` | Active | here | seen |' \
  '| `b-brief.md` | folded | there | seen |'
run
has "bad status word fails" "FAIL: Resources/Research/README.md:7 has status 'Active' for a-brief.md"

new_repo
research_index \
  '| a-brief.md | active | here | seen |' \
  '| `b-brief.md` | folded | there | seen |'
run
has "first cell without a backticked name fails" "FAIL: Resources/Research/README.md:7 has no backticked file name in its first column"

new_repo
rm "$D/Resources/Research/README.md"
git -C "$D" rm -q --cached Resources/Research/README.md
run
has "missing Research README fails" "FAIL: Resources/Research/README.md missing"

new_repo
printf '%s\n' '# Research' '' '| Name | Status |' '|---|---|' '| `a-brief.md` | active |' > "$D/Resources/Research/README.md"
run
has "Research README without a Brief table fails" "FAIL: Resources/Research/README.md has no table whose first column is Brief"

new_repo
printf '%s\n' 'echo new' > "$D/Vault/Scripts/new.sh"
git -C "$D" add Vault/Scripts/new.sh
run
has "script missing from the Scripts README fails" "FAIL: Vault/Scripts/README.md has no row for new.sh"

new_repo
printf '%s\n' 'exit 0' > "$D/Vault/Scripts/tests/new-regression.sh"
git -C "$D" add Vault/Scripts/tests/new-regression.sh
run
has "test missing from the Scripts README fails" "FAIL: Vault/Scripts/README.md has no row for tests/new-regression.sh"

new_repo
scripts_index '| `run.sh` | Runs. | By hand. |' '| `util.sh` | Helps. | `run.sh` |' '| `old.sh` | Gone. | By hand. |'
run
has "Scripts README names a file that does not exist fails" "FAIL: Vault/Scripts/README.md:7 names old.sh, which is not a file in Vault/Scripts/, lib/ or tests/"

new_repo
rm "$D/Vault/Scripts/README.md"
git -C "$D" rm -q --cached Vault/Scripts/README.md
run
has "missing Scripts README fails" "FAIL: Vault/Scripts/README.md missing"

new_repo
mkdir -p "$D/Vault/Scripts/tests/__pycache__"
printf 'junk\n' > "$D/Vault/Scripts/tests/__pycache__/x.pyc"
printf '%s\n' 'echo scratch' > "$D/Vault/Scripts/scratch.sh"
printf '%s\n' 'x=2' > "$D/Vault/Scripts/lib/local.sh"
# Fixture check: the .pyc must be ignored, or the case proves less.
if git -C "$D" check-ignore -q -- Vault/Scripts/tests/__pycache__/x.pyc; then
  ok "fixture: __pycache__ is git-ignored"
else
  bad "fixture: __pycache__ is git-ignored" "git check-ignore did not report it"
fi
run
clean "ignored or untracked junk under Vault/Scripts/ passes"

new_repo
mkdir -p "$D/Vault/Scripts/lib/deep"
printf '%s\n' 'x=3' > "$D/Vault/Scripts/lib/deep/nested.sh"
mkdir -p "$D/Resources/Research/archive"
printf '%s\n' '# old' > "$D/Resources/Research/archive/old-brief.md"
git -C "$D" add -A
run
clean "files in deeper subfolders are out of scope and pass"

D="$T/nogit"
mkdir -p "$D/Resources/Research" "$D/Vault/Scripts"
printf '%s\n' '# Research' > "$D/Resources/Research/README.md"
printf '%s\n' '# Scripts' > "$D/Vault/Scripts/README.md"
run
has "outside a git checkout fails" "FAIL: git ls-files could not list Resources/Research/"

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
