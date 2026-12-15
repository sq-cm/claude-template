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
# Plan 243: the Notes -> Inbox mover and the SessionStart hook that runs both.
NOTES_SCRIPT="${MIGRATE_NOTES_SCRIPT:-Vault/Scripts/migrate-notes-to-inbox.sh}"
HOOK_SCRIPT="${ONBOARDING_HOOK:-.claude/hooks/session-start-onboarding.sh}"
[ -f "$NOTES_SCRIPT" ] || { echo "Cannot find $NOTES_SCRIPT. Run this from the repo root."; exit 2; }
[ -f "$HOOK_SCRIPT" ] || { echo "Cannot find $HOOK_SCRIPT. Run this from the repo root."; exit 2; }
NOTES_SCRIPT="$(cd "$(dirname "$NOTES_SCRIPT")" && pwd)/$(basename "$NOTES_SCRIPT")"
HOOK_SCRIPT="$(cd "$(dirname "$HOOK_SCRIPT")" && pwd)/$(basename "$HOOK_SCRIPT")"
unset CLAUDE_TEMPLATE_MAINTAINER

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
  cp "$SRC_SCRIPT" "$NOTES_SCRIPT" "$D/Vault/Scripts/"
  EXT="$T/ext-$1"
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
snap() { (cd "$D" && find Projects Work Chats Inbox Workspace -print 2>/dev/null | LC_ALL=C sort; find Projects Work Chats Inbox Workspace -type f -exec cksum {} + 2>/dev/null | LC_ALL=C sort); nsnap; }

# Notes/ and Inbox/ (with their link targets), plus the case's external
# fixtures under $EXT and their contents.
nsnap() {
  (cd "$D" && find Notes Inbox -print 2>/dev/null | LC_ALL=C sort; find Notes Inbox -type f -exec cksum {} + 2>/dev/null | LC_ALL=C sort
   for l in Notes Inbox; do [ -L "$l" ] && echo "$l -> $(readlink "$l")"; done)
  find "$EXT" -print 2>/dev/null | LC_ALL=C sort
  find "$EXT" -type f -exec cksum {} + 2>/dev/null | LC_ALL=C sort
}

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

# ---- Notes -> Inbox mover (plan 243): a linked Notes/ or Inbox/ root is
# refused before anything moves; ordinary folders still merge.
REFUSE="Notes → Inbox: skipped, nothing moved."
notes_run() { OUT=$(bash "$D/Vault/Scripts/migrate-notes-to-inbox.sh" "$@" 2>&1); CODE=$?; }

# Ordinary folders: merge into Inbox/, keep clashes, move a nested link as a link.
newcase notes-plain
mkdir -p "$D/Notes/sub" "$D/Inbox/sub" "$EXT/shared"
echo a > "$D/Notes/a.md"; echo h > "$D/Notes/.hidden"; echo x > "$D/Notes/sub/x.md"
echo mine > "$D/Notes/clash.md"; echo keep > "$D/Inbox/clash.md"; echo y > "$D/Inbox/sub/y.md"
echo s > "$EXT/shared/s.md"
ln -s "$EXT/shared" "$D/Notes/ln"
notes_run
expect "notes plain: clash kept, exits 1" 1 "moved 4 item(s); 1 left in Notes/"
check "notes plain: merged into Inbox/" '[ -f "$D/Inbox/a.md" ] && [ -f "$D/Inbox/.hidden" ] && [ -f "$D/Inbox/sub/x.md" ] && [ -f "$D/Inbox/sub/y.md" ]'
check "notes plain: clash preserved both sides" '[ "$(cat "$D/Inbox/clash.md")" = keep ] && [ "$(cat "$D/Notes/clash.md")" = mine ]'
check "notes plain: nested link moved as a link" '[ -L "$D/Inbox/ln" ] && [ "$(readlink "$D/Inbox/ln")" = "$EXT/shared" ] && [ -f "$EXT/shared/s.md" ] && [ ! -e "$D/Inbox/s.md" ]'
rm -f "$D/Notes/clash.md"
notes_run
expect "notes plain: re-run finishes" 0 "Notes/ removed."
check "notes plain: Notes/ gone" '[ ! -e "$D/Notes" ] && [ ! -L "$D/Notes" ]'

# Notes/ is a live link, then a dangling link: one refusal text, nothing touched.
newcase notes-link
mkdir -p "$EXT/notes-target/sub"
echo n > "$EXT/notes-target/n.md"; echo m > "$EXT/notes-target/sub/m.md"
ln -s "$EXT/notes-target" "$D/Notes"
before="$(nsnap)"
notes_run
expect "notes link: refused, exits 1" 1 "$REFUSE"
expect "notes link: names Notes/" 1 "link: Notes/"
LIVE_OUT="$OUT"
check "notes link: nothing changed" '[ "$(nsnap)" = "$before" ]'
check "notes link: Inbox/ not created" '[ ! -e "$D/Inbox" ] && [ ! -L "$D/Inbox" ]'
notes_run --hook
expect "notes link: hook mode exits 0 and refuses" 0 "$REFUSE"
check "notes link: still nothing changed" '[ "$(nsnap)" = "$before" ]'

newcase notes-dangling
ln -s "$EXT/missing" "$D/Notes"
before="$(nsnap)"
notes_run
expect "notes dangling: refused, exits 1" 1 "link: Notes/"
check "notes dangling: same refusal text as a live link" '[ "$OUT" = "$LIVE_OUT" ]'
check "notes dangling: nothing created" '[ "$(nsnap)" = "$before" ] && [ ! -e "$D/Inbox" ] && [ ! -e "$EXT/missing" ]'
notes_run --hook
expect "notes dangling: hook mode exits 0" 0 "$REFUSE"

# Inbox/ is a live link, then a dangling link, with a real Notes/.
newcase inbox-link
mkdir -p "$D/Notes" "$EXT/inbox-target"
echo n > "$D/Notes/n.md"; echo i > "$EXT/inbox-target/i.md"
ln -s "$EXT/inbox-target" "$D/Inbox"
before="$(nsnap)"
notes_run
expect "inbox link: refused, exits 1" 1 "$REFUSE"
expect "inbox link: names Inbox/" 1 "link: Inbox/"
lacks "inbox link: does not blame Notes/" "link: Notes/"
check "inbox link: nothing changed" '[ "$(nsnap)" = "$before" ] && [ ! -e "$EXT/inbox-target/n.md" ]'
notes_run --hook
expect "inbox link: hook mode exits 0" 0 "link: Inbox/"

newcase inbox-dangling
mkdir -p "$D/Notes"
echo n > "$D/Notes/n.md"
ln -s "$EXT/missing" "$D/Inbox"
before="$(nsnap)"
notes_run
expect "inbox dangling: refused, exits 1" 1 "link: Inbox/"
check "inbox dangling: nothing created" '[ "$(nsnap)" = "$before" ] && [ ! -e "$EXT/missing" ] && [ -f "$D/Notes/n.md" ]'

# The whole project reached through a symlinked ancestor: still migrates.
newcase anc-real/vault
mkdir -p "$D/Notes"
echo a > "$D/Notes/a.md"
ln -s "$T/anc-real" "$T/anc-link"
D="$T/anc-link/vault"
notes_run
expect "symlinked ancestor: ordinary folders migrate" 0 "Notes/ removed."
check "symlinked ancestor: file arrived" '[ -f "$T/anc-real/vault/Inbox/a.md" ] && [ ! -e "$T/anc-real/vault/Notes" ]'

# Windows junctions at the roots.
case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    newcase junction-notes
    mkdir -p "$EXT/jt"; echo j > "$EXT/jt/j.md"
    if cmd //c mklink //J "$(cygpath -w "$D/Notes")" "$(cygpath -w "$EXT/jt")" >/dev/null 2>&1; then
      before="$(nsnap)"
      notes_run
      expect "junction: Notes/ refused" 1 "link: Notes/"
      check "junction: Notes/ target untouched" '[ "$(nsnap)" = "$before" ] && [ ! -e "$D/Inbox" ]'
    else
      bad "junction: Notes/" "could not create a junction"
    fi
    newcase junction-inbox
    mkdir -p "$D/Notes" "$EXT/jt"; echo n > "$D/Notes/n.md"
    if cmd //c mklink //J "$(cygpath -w "$D/Inbox")" "$(cygpath -w "$EXT/jt")" >/dev/null 2>&1; then
      before="$(nsnap)"
      notes_run
      expect "junction: Inbox/ refused" 1 "link: Inbox/"
      check "junction: Inbox/ target untouched" '[ "$(nsnap)" = "$before" ]'
    else
      bad "junction: Inbox/" "could not create a junction"
    fi
    ;;
  *) echo "SKIP (not run): junction linked-root cases need Windows" ;;
esac

# ---- SessionStart hook: dispatch reaches the mover and the notice is right.
hookcase() { newcase "$1"; mkdir -p "$D/.claude/agents"; : > "$D/AGENTS.md"; LOG="$D/Vault/Memory/onboarding-errors.md"; NSTATE="$D/Vault/Memory/.notes-migration-state"; }
hook_run() {
  local out
  out=$(CLAUDE_PROJECT_DIR="$D" CLAUDE_CONFIG_DIR="$EXT-config" CLAUDE_CODE_PLUGIN_CACHE_DIR="" bash "$HOOK_SCRIPT" 2>/dev/null); CODE=$?
  OUT=$(printf '%s' "$out" | jq -r '.systemMessage // empty' 2>/dev/null)
}
ran() { grep -qF "$REFUSE" "$LOG" 2>/dev/null; }

if ! command -v jq >/dev/null 2>&1; then
  echo "SKIP (not run): SessionStart hook cases need jq"
else
  # Linked Notes/: refused; Workspace stage still moves an unrelated root.
  hookcase hook-notes-link
  mkdir -p "$EXT/nt" "$D/Projects/Acme"
  echo n > "$EXT/nt/n.md"; echo a > "$D/Projects/Acme/a.md"
  ln -s "$EXT/nt" "$D/Notes"
  before="$(nsnap)"
  hook_run
  check "hook notes link: exits 0" '[ "$CODE" -eq 0 ]'
  check "hook notes link: mover ran and refused" 'ran'
  expect "hook notes link: notice names the link" 0 "link to another folder"
  expect "hook notes link: notice names Notes/" 0 "another folder: Notes/."
  lacks "hook notes link: not called tracked files" "git still tracks"
  lacks "hook notes link: not called a clash" "same names"
  check "hook notes link: Notes and target untouched" '[ "$(nsnap)" = "$before" ]'
  check "hook notes link: Workspace stage still moved Projects/" '[ -f "$D/Workspace/Projects/Acme/a.md" ] && [ ! -e "$D/Projects" ]'
  hook_run
  lacks "hook notes link: repeat run is quiet" "Notes/"
  check "hook notes link: refusal logged once" '[ "$(grep -cF "$REFUSE" "$LOG")" -eq 1 ]'
  check "hook notes link: state kept" '[ -f "$NSTATE" ]'

  # Dangling Notes/ link: dispatch still happens, notice once, state kept.
  hookcase hook-notes-dangling
  ln -s "$EXT/missing" "$D/Notes"
  hook_run
  check "hook notes dangling: exits 0" '[ "$CODE" -eq 0 ]'
  check "hook notes dangling: mover ran and refused" 'ran'
  expect "hook notes dangling: notice names the link" 0 "link to another folder"
  check "hook notes dangling: state kept" '[ -f "$NSTATE" ]'
  hook_run
  lacks "hook notes dangling: repeat run is quiet" "Notes/"
  check "hook notes dangling: refusal logged once" '[ "$(grep -cF "$REFUSE" "$LOG")" -eq 1 ]'
  check "hook notes dangling: nothing created" '[ ! -e "$EXT/missing" ] && [ -L "$D/Notes" ]'

  # Linked Inbox/ with a real Notes/: both stages refuse; nothing moves.
  hookcase hook-inbox-link
  mkdir -p "$D/Notes" "$EXT/it"
  echo n > "$D/Notes/n.md"; echo i > "$EXT/it/i.md"
  ln -s "$EXT/it" "$D/Inbox"
  before="$(nsnap)"
  hook_run
  check "hook inbox link: exits 0" '[ "$CODE" -eq 0 ]'
  check "hook inbox link: mover ran and refused" 'ran'
  expect "hook inbox link: notice names Inbox/" 0 "another folder: Inbox/."
  lacks "hook inbox link: not called a clash" "same names"
  check "hook inbox link: nothing changed" '[ "$(nsnap)" = "$before" ]'

  # Ordinary Notes/: moved to Inbox/, then on into Workspace/Inbox/.
  hookcase hook-plain
  mkdir -p "$D/Notes"
  echo a > "$D/Notes/a.md"
  hook_run
  check "hook plain: exits 0" '[ "$CODE" -eq 0 ]'
  lacks "hook plain: no Notes notice" "Notes/ wasn't moved"
  check "hook plain: file reached Workspace/Inbox/" '[ -f "$D/Workspace/Inbox/a.md" ] && [ ! -e "$D/Notes" ] && [ ! -e "$NSTATE" ]'
fi

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
