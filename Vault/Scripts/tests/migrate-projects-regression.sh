#!/usr/bin/env bash
# Regression test for Vault/Scripts/migrate-projects-to-work.sh (plan 240-1).
# Every case runs on a copy of the script inside a throwaway temp repo; the
# real repo's Projects/ is never touched.

set -u

SRC_SCRIPT="${MIGRATE_PROJECTS_SCRIPT:-Vault/Scripts/migrate-projects-to-work.sh}"
[ -f "$SRC_SCRIPT" ] || { echo "Cannot find $SRC_SCRIPT. Run this from the repo root."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found; the script needs it."; exit 2; }
SRC_SCRIPT="$(cd "$(dirname "$SRC_SCRIPT")" && pwd)/$(basename "$SRC_SCRIPT")"

T=$(mktemp -d "${TMPDIR:-/tmp}/migrate-projects-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

failures=0
passes=0
OUT=""
CODE=0

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

newcase() {
  D="$T/$1"
  mkdir -p "$D/Vault/Scripts" "$D/Vault/Memory" "$D/Work/Projects/Template"
  cp "$SRC_SCRIPT" "$D/Vault/Scripts/"
  echo tracked > "$D/Work/Projects/Template/README.md"
  git -C "$D" init -q 2>/dev/null
  git -C "$D" add Work/Projects/Template/README.md
  STATE="$D/Vault/Memory/.projects-migration-state"
}

run() { OUT=$(bash "$D/Vault/Scripts/migrate-projects-to-work.sh" "$@" 2>&1); CODE=$?; }

expect() {
  if [ "$CODE" -ne "$2" ]; then bad "$1" "exit $CODE, expected $2"; return; fi
  if [ "$3" = empty ]; then
    [ -z "$OUT" ] || { bad "$1" "expected no output, got: $(printf '%s' "$OUT" | head -1)"; return; }
  else
    case "$OUT" in *"$3"*) ;; *) bad "$1" "output lacks '$3': $(printf '%s' "$OUT" | head -1)"; return ;; esac
  fi
  ok "$1"
}

check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }

# Fresh clone: no Projects/ at all.
newcase fresh
run --hook
expect "fresh clone: silent no-op" 0 empty
check "fresh clone: no Projects/ created" '[ ! -e "$D/Projects" ]'

# Old clone with projects (plus a dotfile and a .DS_Store).
newcase old
mkdir -p "$D/Projects/Acme/01 Brief" "$D/Projects/Beta"
echo a > "$D/Projects/Acme/01 Brief/brief.md"
echo h > "$D/Projects/.hidden"
echo x > "$D/Projects/.DS_Store"
run --hook
expect "old clone: hook reports the move" 0 "moved 3 item(s)"
expect "old clone: lists a moved project" 0 "moved: Acme"
expect "old clone: says Projects/ removed" 0 "Projects/ removed."
check "old clone: Acme moved with contents" '[ -f "$D/Work/Projects/Acme/01 Brief/brief.md" ]'
check "old clone: Beta and dotfile moved" '[ -d "$D/Work/Projects/Beta" ] && [ -f "$D/Work/Projects/.hidden" ]'
check "old clone: Projects/ removed" '[ ! -e "$D/Projects" ]'
check "old clone: tracked Template untouched" '[ "$(cat "$D/Work/Projects/Template/README.md")" = tracked ]'
check "old clone: no state file left" '[ ! -e "$STATE" ]'

check "old clone: .DS_Store deleted, not moved" '[ ! -e "$D/Work/Projects/.DS_Store" ]'

# Second run after a complete move.
run --hook
expect "second run: silent in hook mode" 0 empty

# Clash: same name on both sides; nothing may move.
newcase clash
mkdir -p "$D/Projects/Acme" "$D/Projects/Beta" "$D/Work/Projects/Acme"
echo old > "$D/Projects/Acme/a.md"
echo new > "$D/Work/Projects/Acme/a.md"
run
expect "clash: exits 1 interactively" 1 "clash: Acme"
check "clash: Beta not moved either" '[ -d "$D/Projects/Beta" ] && [ ! -e "$D/Work/Projects/Beta" ]'
check "clash: destination file unchanged" '[ "$(cat "$D/Work/Projects/Acme/a.md")" = new ]'
check "clash: source file unchanged" '[ "$(cat "$D/Projects/Acme/a.md")" = old ]'
run --hook
expect "clash: hook mode exits 0 and reports" 0 "clash: Acme"
run --hook
expect "clash: repeat hook run is quiet" 0 empty

# Resumed partial move: Acme already moved by an earlier run, Beta still left.
newcase resume
mkdir -p "$D/Projects/Beta" "$D/Work/Projects/Acme"
echo b > "$D/Projects/Beta/b.md"
run --hook
expect "resume: moves the rest" 0 "moved: Beta"
check "resume: Beta arrived" '[ -f "$D/Work/Projects/Beta/b.md" ] && [ -d "$D/Work/Projects/Acme" ]'
check "resume: Projects/ removed" '[ ! -e "$D/Projects" ]'

# Leftover Projects/Template beside real projects.
newcase template
mkdir -p "$D/Projects/Template" "$D/Projects/Acme"
echo mine > "$D/Projects/Template/notes.md"
run --hook
expect "template: moves the projects" 0 "moved: Acme"
expect "template: says the leftover was left" 0 "Left Projects/Template/ in place"
case "$OUT" in *"clash"*) bad "template: not counted as a clash" "$OUT" ;; *) ok "template: not counted as a clash" ;; esac
check "template: leftover stays put" '[ -f "$D/Projects/Template/notes.md" ]'
check "template: not merged into tracked Template" '[ ! -e "$D/Work/Projects/Template/notes.md" ]'
check "template: Projects/ kept for the leftover" '[ -d "$D/Projects" ]'
run --hook
expect "template: second hook run is quiet" 0 empty
run
expect "template: interactive run still says so" 0 "Left Projects/Template/ in place"

# OS noise files on both sides: deleted from Projects/, never a clash.
newcase noise
mkdir -p "$D/Projects/Acme"
for f in .DS_Store Thumbs.db desktop.ini; do echo n > "$D/Projects/$f"; echo keep > "$D/Work/Projects/$f"; done
run --hook
expect "noise: moves the project" 0 "moved 1 item(s)"
case "$OUT" in *"clash"*) bad "noise: not counted as a clash" "$OUT" ;; *) ok "noise: not counted as a clash" ;; esac
check "noise: Projects/ removed" '[ ! -e "$D/Projects" ]'
check "noise: destination copies untouched" '[ "$(cat "$D/Work/Projects/Thumbs.db")" = keep ]'

newcase noise-src
mkdir -p "$D/Projects"
echo n > "$D/Projects/desktop.ini"
echo n > "$D/Projects/Thumbs.db"
run --hook
expect "noise only: silent in hook mode" 0 empty
check "noise only: not moved, Projects/ removed" '[ ! -e "$D/Projects" ] && [ ! -e "$D/Work/Projects/desktop.ini" ]'

# Template holding only scaffolding (.keep, noise, empty dirs) is cleared.
newcase template-scaffold
mkdir -p "$D/Projects/Template/01 Briefs" "$D/Projects/Template/02 Drafts/empty" "$D/Projects/Acme"
touch "$D/Projects/Template/01 Briefs/.keep" "$D/Projects/Template/.DS_Store" "$D/Projects/Template/02 Drafts/Thumbs.db"
run --hook
expect "template scaffold: moves the projects" 0 "moved: Acme"
case "$OUT" in *"Left Projects/Template/"*) bad "template scaffold: not reported as left" "$OUT" ;; *) ok "template scaffold: not reported as left" ;; esac
check "template scaffold: Projects/ removed" '[ ! -e "$D/Projects" ]'
check "template scaffold: nothing merged into tracked Template" '[ ! -e "$D/Work/Projects/Template/01 Briefs" ]'

newcase template-scaffold-only
mkdir -p "$D/Projects/Template/01 Briefs"
touch "$D/Projects/Template/01 Briefs/.keep"
run
expect "template scaffold only: Projects/ removed" 0 "Projects/ removed."
check "template scaffold only: gone" '[ ! -e "$D/Projects" ]'

newcase template-real-file
mkdir -p "$D/Projects/Template/01 Briefs"
touch "$D/Projects/Template/01 Briefs/.keep"
echo mine > "$D/Projects/Template/01 Briefs/brief.md"
run --hook
expect "template with a real file: left and reported" 0 "Left Projects/Template/ in place"
check "template with a real file: .keep and file kept" '[ -f "$D/Projects/Template/01 Briefs/.keep" ] && [ -f "$D/Projects/Template/01 Briefs/brief.md" ]'

# Template-only leftover from the start.
newcase template-only
mkdir -p "$D/Projects/Template"
echo mine > "$D/Projects/Template/notes.md"
run --hook
expect "template only: reported once" 0 "Left Projects/Template/ in place"
run --hook
expect "template only: then quiet" 0 empty

# Projects/ still tracked by git (pull not yet done).
newcase tracked
mkdir -p "$D/Projects/Template" "$D/Projects/Acme"
echo t > "$D/Projects/Template/README.md"
git -C "$D" add Projects/Template/README.md
run --hook
expect "tracked: skipped" 0 "skipped. Git still tracks"
check "tracked: nothing moved" '[ -d "$D/Projects/Acme" ] && [ ! -e "$D/Work/Projects/Acme" ]'

# Projects as a symlink to someone's real folder.
newcase symlink
mkdir -p "$T/elsewhere/Acme"
ln -s "$T/elsewhere" "$D/Projects"
run --hook
expect "symlink: skipped" 0 "is a link to another folder"
check "symlink: link and target untouched" '[ -L "$D/Projects" ] && [ -d "$T/elsewhere/Acme" ] && [ ! -e "$D/Work/Projects/Acme" ]'
run
expect "symlink: exits 1 interactively" 1 "is a link to another folder"

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
