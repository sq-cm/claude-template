#!/usr/bin/env bash
# Regression test for validate.sh Check 6 (internal markdown links resolve).
# Extracts the real Check 6 block at run time and runs it against throwaway
# git repos under a temp directory, one repo per case, so no case depends on
# this clone's local git-ignored files.
#
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

VALIDATOR="${LINK_CHECK_VALIDATOR:-Vault/Scripts/validate.sh}"
[ -f "$VALIDATOR" ] || { echo "Cannot find $VALIDATOR. Run this from the repo root."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/link-check-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT
# Stops git finding a repository above $T for the outside-a-checkout case.
export GIT_CEILING_DIRECTORIES="$T"

awk -v out="$T/check6.sh" '
  /^echo "--- Check 6:/ { s = NR; f = 1 }
  /^echo "--- Check 7:/ { e = NR; f = 0 }
  f { print > out }
  END { exit !(s && e > s) }
' "$VALIDATOR" || { echo "Check 6 or Check 7 marker missing in $VALIDATOR"; exit 2; }

cat > "$T/run_check6.sh" <<'SH'
# Stubs for validate.sh's reporting helpers, then the extracted Check 6.
fail() { echo "FAIL: $*"; }
warn() { echo "WARN: $*"; }
pass() { echo "PASS: $*"; }
PROJECT_ROOT="$1"
source "$2"
echo "check6_pass=$check6_pass"
SH

failures=0
passes=0
N=0
D=""
OUT=""

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

# A fresh repo: Memory/ holds a tracked file, Projects/ is ignored except
# Template/, and *.local.md is ignored everywhere. Files are staged, not
# committed; Check 6 lists the index, so staged counts as tracked.
new_repo() {
  N=$((N + 1))
  D="$T/case$N"
  mkdir -p "$D/Memory" "$D/Projects/Template" "$D/docs" || exit 2
  git -C "$D" init -q 2>/dev/null || { echo "git init failed"; exit 2; }
  printf '%s\n' 'Projects/*' '!Projects/Template/' '*.local.md' > "$D/.gitignore"
  printf '%s\n' '# Seed' '[Memory](Memory/AGENTS.md)' > "$D/README.md"
  printf '%s\n' '# Memory' > "$D/Memory/AGENTS.md"
  printf '%s\n' '# Template' > "$D/Projects/Template/CONTEXT.md"
  git -C "$D" add -A || exit 2
}

run() { OUT=$(bash "$T/run_check6.sh" "$D" "$T/check6.sh" 2>&1); }

has() {
  case "$OUT" in *"$2"*) ok "$1" ;; *) bad "$1" "output lacks '$2': $(printf '%s' "$OUT" | tr '\n' '|')" ;; esac
}
clean() {
  case "$OUT" in
    *"check6_pass=true"*) case "$OUT" in *"FAIL:"*) bad "$1" "unexpected FAIL: $(printf '%s' "$OUT" | tr '\n' '|')" ;; *) ok "$1" ;; esac ;;
    *) bad "$1" "Check 6 did not pass: $(printf '%s' "$OUT" | tr '\n' '|')" ;;
  esac
}

new_repo
run
clean "control: seed repo passes"

new_repo
printf '%s\n' '[gone](missing.md)' > "$D/docs/guide.md"
git -C "$D" add docs/guide.md
run
has "tracked broken link fails" "FAIL: Broken link in docs/guide.md: 'missing.md'"

new_repo
printf '%s\n' 'Intro' '  <!-- note' '[gone](missing-a.md)' '-->' '<!-- one line [gone](missing-b.md) --> after' > "$D/docs/comment.md"
git -C "$D" add docs/comment.md
run
clean "link inside a line-start comment passes"

new_repo
printf '%s\n' 'Intro' '<!-- never closed' '[gone](missing.md)' > "$D/docs/unclosed.md"
git -C "$D" add docs/unclosed.md
run
has "unclosed comment fails" "FAIL: Unclosed HTML comment in docs/unclosed.md"

new_repo
printf '%s\n' 'Inline `<!--` mid-line' '[gone](missing.md)' > "$D/docs/inline.md"
git -C "$D" add docs/inline.md
run
has "mid-line <!-- does not hide a later broken link" "FAIL: Broken link in docs/inline.md: 'missing.md'"

new_repo
printf '%s\n' 'Intro' '```bash' 'echo hi' > "$D/docs/fence.md"
git -C "$D" add docs/fence.md
run
has "unclosed fence fails" "FAIL: Unclosed code fence in docs/fence.md"

new_repo
mkdir -p "$D/docs/sub dir"
printf '%s\n' '[log](../../Memory/run%20notes.local.md)' > "$D/docs/sub dir/note.md"
git -C "$D" add "docs/sub dir/note.md"
run
clean "ignored missing target whose parent holds a tracked file passes (space and .. in path)"

new_repo
mkdir -p "$D/Projects/Client B"
printf '%s\n' '[a](../Projects/Client%20A/CONTEXT.md)' '[b](../Projects/Client%20B/CONTEXT.md)' > "$D/docs/projects.md"
git -C "$D" add docs/projects.md
# Fixture check: both targets must be git-ignored, or the case proves nothing.
if git -C "$D" check-ignore -q -- "Projects/Client A/CONTEXT.md" &&
   git -C "$D" check-ignore -q -- "Projects/Client B/CONTEXT.md"; then
  ok "fixture: Projects/ targets are git-ignored"
else
  bad "fixture: Projects/ targets are git-ignored" "git check-ignore did not report them"
fi
run
has "ignored missing target, parent absent, fails" "FAIL: Broken link in docs/projects.md: '../Projects/Client%20A/CONTEXT.md'"
has "ignored missing target, parent present but untracked, fails" "FAIL: Broken link in docs/projects.md: '../Projects/Client%20B/CONTEXT.md'"

new_repo
printf '%s\n' '[gone](missing.md)' > "$D/docs/untracked.md"
run
has "untracked not-ignored file with a broken link fails" "FAIL: Broken link in docs/untracked.md: 'missing.md'"

new_repo
printf '%s\n' '- ```bash' '  [gone](missing.md)' '  ```' 'Text' > "$D/docs/listfence.md"
git -C "$D" add docs/listfence.md
run
clean "fence opened on a list line closes, and a link inside it is skipped"

new_repo
printf '%s\n' '- ```bash' '  echo hi' '  ```' '[gone](missing.md)' '1. ~~~' '   echo hi' '   ~~~' > "$D/docs/between.md"
git -C "$D" add docs/between.md
run
has "broken link between two list-line fences fails" "FAIL: Broken link in docs/between.md: 'missing.md'"

new_repo
printf '[x](bad\377.md)\n[gone](missing.md)\n' > "$D/docs/bytes.md"
git -C "$D" add docs/bytes.md
run
has "a non-UTF-8 byte in a link does not hide a later broken link" "FAIL: Broken link in docs/bytes.md: 'missing.md'"
has "a broken link containing a non-UTF-8 byte fails" "FAIL: Broken link in docs/bytes.md: 'bad"

new_repo
printf '%s\n' '```' '- ```' '[gone](missing.md)' '```' > "$D/docs/inner.md"
git -C "$D" add docs/inner.md
run
clean "a list-marker fence line inside a fence does not close it"

new_repo
printf '%s\n' '> Example:' '> ```markdown' '> [gone](missing.md)' '> ```' 'Text' > "$D/docs/quotefence.md"
git -C "$D" add docs/quotefence.md
run
clean "a link inside a blockquote fence is skipped"

new_repo
printf '%s\n' '> ```' '> code' '> ```' '[gone](missing.md)' > "$D/docs/afterquote.md"
git -C "$D" add docs/afterquote.md
run
has "a broken link after a closed blockquote fence fails" "FAIL: Broken link in docs/afterquote.md: 'missing.md'"

new_repo
printf '%s\n' '> ```' '> code' '' '[gone](missing.md)' '- ```' '  x' '  ```' > "$D/docs/quoteends.md"
git -C "$D" add docs/quoteends.md
run
has "a blockquote fence ends with its blockquote, so a later broken link fails" "FAIL: Broken link in docs/quoteends.md: 'missing.md'"

new_repo
printf '%s\n' '```' '> ```' '[gone](missing.md)' '```' > "$D/docs/quoteinside.md"
git -C "$D" add docs/quoteinside.md
run
clean "a quoted fence line inside a plain fence does not close it"

new_repo
printf '%s\n' '[gone](missing.md)' > "$D/docs/locked.md"
git -C "$D" add docs/locked.md
chmod 000 "$D/docs/locked.md"
if { : < "$D/docs/locked.md"; } 2>/dev/null; then
  echo "skip  unreadable file fails (chmod cannot block reads here, e.g. root or Git Bash)"
else
  run
  has "an unreadable .md file fails" "FAIL: Unreadable file docs/locked.md"
fi
chmod 644 "$D/docs/locked.md"

D="$T/nogit"
mkdir -p "$D" || exit 2
printf '%s\n' '[gone](missing.md)' > "$D/a.md"
run
has "outside a git checkout fails" "FAIL: git ls-files found no .md files"

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
