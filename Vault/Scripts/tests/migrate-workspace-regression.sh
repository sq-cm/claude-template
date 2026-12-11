#!/usr/bin/env bash
# Regression test for Vault/Scripts/migrate-to-workspace.sh (plan 241).
# Every case runs on a copy of the script inside a throwaway temp repo that is
# set up as after the template pull (tracked READMEs already in Workspace/);
# the real repo's folders are never touched.

set -u

SRC_SCRIPT="${MIGRATE_WORKSPACE_SCRIPT:-Vault/Scripts/migrate-to-workspace.sh}"
[ -f "$SRC_SCRIPT" ] || { echo "Cannot find $SRC_SCRIPT. Run this from the repo root."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found; the script needs it."; exit 2; }
SRC_SCRIPT="$(cd "$(dirname "$SRC_SCRIPT")" && pwd)/$(basename "$SRC_SCRIPT")"

T=$(mktemp -d "${TMPDIR:-/tmp}/migrate-workspace-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

failures=0
passes=0
OUT=""
CODE=0

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

newcase() {
  D="$T/$1"
  mkdir -p "$D/Vault/Scripts" "$D/Vault/Memory" "$D/Workspace/Projects/Template" "$D/Workspace/Chats" "$D/Workspace/Inbox"
  cp "$SRC_SCRIPT" "$D/Vault/Scripts/"
  echo tracked > "$D/Workspace/Projects/Template/README.md"
  echo tracked > "$D/Workspace/Chats/README.md"
  echo tracked > "$D/Workspace/Inbox/README.md"
  git -C "$D" init -q 2>/dev/null
  git -C "$D" add Workspace
  STATE="$D/Vault/Memory/.workspace-migration-state"
}

run() { OUT=$(bash "$D/Vault/Scripts/migrate-to-workspace.sh" "$@" 2>&1); CODE=$?; }

expect() {
  if [ "$CODE" -ne "$2" ]; then bad "$1" "exit $CODE, expected $2"; return; fi
  if [ "$3" = empty ]; then
    [ -z "$OUT" ] || { bad "$1" "expected no output, got: $(printf '%s' "$OUT" | head -1)"; return; }
  else
    case "$OUT" in *"$3"*) ;; *) bad "$1" "output lacks '$3': $(printf '%s' "$OUT" | head -1)"; return ;; esac
  fi
  ok "$1"
}

lacks() { case "$OUT" in *"$2"*) bad "$1" "output has '$2'" ;; *) ok "$1" ;; esac; }

check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }

# Snapshot of every path in the old and new folders (links listed, not
# followed), plus file contents. Vault/Memory is left out: the state file
# changes there by design.
snap() { (cd "$D" && find Projects Work Chats Inbox Workspace -print 2>/dev/null | LC_ALL=C sort; find Projects Work Chats Inbox Workspace -type f -exec cksum {} + 2>/dev/null | LC_ALL=C sort); }

# Fresh clone: no old folders at all.
newcase fresh
run --hook
expect "fresh: silent no-op" 0 empty
check "fresh: no old folder created" '[ ! -e "$D/Projects" ] && [ ! -e "$D/Work" ] && [ ! -e "$D/Chats" ] && [ ! -e "$D/Inbox" ]'

# Old root layout: Projects/, Chats/, Inbox/Personal + Team, loose Inbox file.
newcase old
mkdir -p "$D/Projects/Acme/01 Brief" "$D/Projects/Beta" "$D/Chats/2026-12-01 idea" "$D/Inbox/Personal" "$D/Inbox/Team"
echo a > "$D/Projects/Acme/01 Brief/brief.md"
echo h > "$D/Projects/.hidden"
echo c > "$D/Chats/2026-12-01 idea/notes.md"
echo n > "$D/Inbox/Personal/Notes.md"
echo t > "$D/Inbox/Team/standup.md"
echo l > "$D/Inbox/loose.md"
run --hook
expect "old: hook reports the move" 0 "moved 7 item(s)"
expect "old: lists a moved project" 0 "moved: Projects/Acme -> Workspace/Projects/Acme"
expect "old: says old folders removed" 0 "Old folders removed."
check "old: project moved with contents" '[ -f "$D/Workspace/Projects/Acme/01 Brief/brief.md" ] && [ -d "$D/Workspace/Projects/Beta" ] && [ -f "$D/Workspace/Projects/.hidden" ]'
check "old: chat moved" '[ -f "$D/Workspace/Chats/2026-12-01 idea/notes.md" ]'
check "old: inbox flattened" '[ -f "$D/Workspace/Inbox/Notes.md" ] && [ -f "$D/Workspace/Inbox/standup.md" ] && [ -f "$D/Workspace/Inbox/loose.md" ]'
check "old: no Personal/Team folders in Workspace/Inbox" '[ ! -e "$D/Workspace/Inbox/Personal" ] && [ ! -e "$D/Workspace/Inbox/Team" ]'
check "old: old roots removed" '[ ! -e "$D/Projects" ] && [ ! -e "$D/Chats" ] && [ ! -e "$D/Inbox" ]'
check "old: tracked READMEs untouched" '[ "$(cat "$D/Workspace/Chats/README.md")" = tracked ] && [ "$(cat "$D/Workspace/Inbox/README.md")" = tracked ] && [ "$(cat "$D/Workspace/Projects/Template/README.md")" = tracked ]'
check "old: no state file left" '[ ! -e "$STATE" ]'

# Re-run after a complete move.
run --hook
expect "re-run: silent in hook mode" 0 empty
run
expect "re-run: interactive is a no-op" 0 empty

# Tonight's layout: Work/Projects plus a link made by /link-folder in Work/.
newcase work
mkdir -p "$D/Work/Projects/Acme" "$D/Work/Projects/Template/01 Briefs" "$T/outside-work/Shared"
echo a > "$D/Work/Projects/Acme/a.md"
touch "$D/Work/Projects/Template/01 Briefs/.keep"
echo s > "$T/outside-work/Shared/s.md"
ln -s "$T/outside-work" "$D/Work/Clients"
run --hook
expect "work: hook reports the move" 0 "moved 2 item(s)"
expect "work: link moved" 0 "moved: Work/Clients -> Workspace/Clients"
check "work: project moved" '[ -f "$D/Workspace/Projects/Acme/a.md" ]'
check "work: link moved as a link" '[ -L "$D/Workspace/Clients" ] && [ "$(readlink "$D/Workspace/Clients")" = "$T/outside-work" ]'
check "work: link target untouched" '[ -f "$T/outside-work/Shared/s.md" ] && [ ! -e "$D/Workspace/Shared" ]'
check "work: scaffold Template cleared, Work/ removed" '[ ! -e "$D/Work" ]'
check "work: nothing merged into tracked Template" '[ ! -e "$D/Workspace/Projects/Template/01 Briefs" ]'

# Both layouts at once (Projects/ never moved, plus Work/).
newcase both
mkdir -p "$D/Projects/Old" "$D/Work/Projects/New"
run
expect "both: moves from both" 0 "moved 2 item(s)"
check "both: both projects arrived" '[ -d "$D/Workspace/Projects/Old" ] && [ -d "$D/Workspace/Projects/New" ]'
check "both: old roots removed" '[ ! -e "$D/Projects" ] && [ ! -e "$D/Work" ]'

# Clash with an existing target: nothing may move.
newcase clash
mkdir -p "$D/Projects/Acme" "$D/Projects/Beta" "$D/Workspace/Projects/Acme" "$D/Chats/c1" "$D/Inbox/Personal"
echo old > "$D/Projects/Acme/a.md"
echo new > "$D/Workspace/Projects/Acme/a.md"
echo n > "$D/Inbox/Personal/n.md"
before="$(snap)"
run
expect "clash: exits 1 interactively" 1 "clash: Projects/Acme"
check "clash: nothing changed" '[ "$(snap)" = "$before" ]'
run --hook
expect "clash: hook mode exits 0 and reports" 0 "clash: Projects/Acme"
run --hook
expect "clash: repeat hook run is quiet" 0 empty
check "clash: still nothing changed" '[ "$(snap)" = "$before" ]'

# Clash between two sources (Inbox/Personal vs Inbox/Team, Projects vs Work/Projects).
newcase source-clash
mkdir -p "$D/Inbox/Personal" "$D/Inbox/Team" "$D/Projects/Acme" "$D/Work/Projects/Acme" "$D/Chats/c1"
echo p > "$D/Inbox/Personal/Notes.md"
echo t > "$D/Inbox/Team/Notes.md"
before="$(snap)"
run
expect "source clash: exits 1" 1 "clash: Inbox/Personal/Notes.md and Inbox/Team/Notes.md would both become Workspace/Inbox/Notes.md"
expect "source clash: projects pair listed" 1 "clash: Projects/Acme and Work/Projects/Acme"
check "source clash: nothing changed" '[ "$(snap)" = "$before" ]'

# Case-folded clashes: against a target, and between sources.
newcase case-clash
mkdir -p "$D/Projects/acme" "$D/Workspace/Projects/ACME-x" "$D/Projects/other-tmp" "$D/Workspace/Projects/OTHER-tmp" "$D/Inbox/Personal" "$D/Inbox/Team"
echo p > "$D/Inbox/Personal/Todo.md"
echo t > "$D/Inbox/Team/TODO.md"
mkdir -p "$D/Work/chats"
before="$(snap)"
run
expect "case clash: target differs only in case" 1 "clash: Projects/other-tmp: Workspace/Projects/ already holds that name"
expect "case clash: sources differ only in case" 1 "clash: Inbox/Personal/Todo.md and Inbox/Team/TODO.md"
expect "case clash: Work/chats vs Workspace/Chats" 1 "clash: Work/chats: Workspace/ already holds that name"
lacks "case clash: acme alone is fine" "Projects/acme:"
check "case clash: nothing changed" '[ "$(snap)" = "$before" ]'

# A link at an old root, or deeper in the walk, stops everything.
newcase link-root
mkdir -p "$T/elsewhere/Acme" "$D/Chats/c1"
ln -s "$T/elsewhere" "$D/Projects"
run --hook
expect "link root: skipped" 0 "a link to another folder"
expect "link root: names it" 0 "link: Projects/"
check "link root: link, target and Chats untouched" '[ -L "$D/Projects" ] && [ -d "$T/elsewhere/Acme" ] && [ ! -e "$D/Workspace/Projects/Acme" ] && [ -d "$D/Chats/c1" ] && [ ! -e "$D/Workspace/Chats/c1" ]'
run
expect "link root: exits 1 interactively" 1 "link: Projects/"

newcase link-deep
mkdir -p "$T/elsewhere2/n" "$D/Inbox/Personal"
echo p > "$D/Inbox/Personal/p.md"
ln -s "$T/elsewhere2" "$D/Inbox/Team"
run
expect "link deep: Inbox/Team link stops the run" 1 "link: Inbox/Team/"
check "link deep: nothing moved" '[ -f "$D/Inbox/Personal/p.md" ] && [ ! -e "$D/Workspace/Inbox/p.md" ] && [ -d "$T/elsewhere2/n" ]'

# OS noise files: not moved, never a clash, deleted with the emptied folder.
newcase noise
mkdir -p "$D/Projects/Acme" "$D/Chats" "$D/Inbox/Personal"
ICON=$'Icon\r'
for f in .DS_Store Thumbs.db desktop.ini "$ICON"; do
  echo n > "$D/Projects/$f"; echo n > "$D/Chats/$f"; echo n > "$D/Inbox/Personal/$f"
  echo keep > "$D/Workspace/Projects/$f"
done
run --hook
expect "noise: moves the project" 0 "moved 1 item(s)"
lacks "noise: not counted as a clash" "clash"
check "noise: old roots removed" '[ ! -e "$D/Projects" ] && [ ! -e "$D/Chats" ] && [ ! -e "$D/Inbox" ]'
check "noise: destination copies untouched" '[ "$(cat "$D/Workspace/Projects/Thumbs.db")" = keep ] && [ "$(cat "$D/Workspace/Projects/$ICON")" = keep ]'
check "noise: not moved into Chats or Inbox" '[ ! -e "$D/Workspace/Chats/.DS_Store" ] && [ ! -e "$D/Workspace/Inbox/desktop.ini" ]'

newcase noise-only
mkdir -p "$D/Inbox/Team"
echo n > "$D/Inbox/Team/.DS_Store"
run --hook
expect "noise only: silent in hook mode" 0 empty
check "noise only: Inbox/ removed" '[ ! -e "$D/Inbox" ]'

# Leftover templates holding real files are reported and kept.
newcase template
mkdir -p "$D/Projects/Template" "$D/Projects/Acme" "$D/Work/Projects/Template"
echo mine > "$D/Projects/Template/notes.md"
echo mine > "$D/Work/Projects/Template/notes.md"
run --hook
expect "template: moves the projects" 0 "moved: Projects/Acme"
expect "template: reports Projects/Template" 0 "Left Projects/Template/ in place"
expect "template: reports Work/Projects/Template" 0 "Left Work/Projects/Template/ in place"
lacks "template: not counted as a clash" "clash"
check "template: leftovers stay put" '[ -f "$D/Projects/Template/notes.md" ] && [ -f "$D/Work/Projects/Template/notes.md" ]'
check "template: not merged into tracked Template" '[ ! -e "$D/Workspace/Projects/Template/notes.md" ]'
run --hook
expect "template: second hook run is quiet" 0 empty
run
expect "template: interactive run still says so" 0 "Left Projects/Template/ in place"

# Old folder still tracked by git (pull not yet done).
newcase tracked
mkdir -p "$D/Chats" "$D/Projects/Acme"
echo t > "$D/Chats/README.md"
git -C "$D" add Chats/README.md
run --hook
expect "tracked: skipped" 0 "skipped. Git still tracks files under Chats/"
check "tracked: nothing moved" '[ -d "$D/Projects/Acme" ] && [ ! -e "$D/Workspace/Projects/Acme" ] && [ -f "$D/Chats/README.md" ]'

# Resumed partial move: Acme already moved by an earlier run, Beta still left.
newcase resume
mkdir -p "$D/Projects/Beta" "$D/Workspace/Projects/Acme"
echo b > "$D/Projects/Beta/b.md"
run --hook
expect "resume: moves the rest" 0 "moved: Projects/Beta"
check "resume: Beta arrived, Projects/ removed" '[ -f "$D/Workspace/Projects/Beta/b.md" ] && [ ! -e "$D/Projects" ]'

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
