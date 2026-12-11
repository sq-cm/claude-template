#!/usr/bin/env bash
# Regression test for Vault/Scripts/link-folder.sh (plans 240-2, 241).
# Runs a copy of the script inside a throwaway temp repo, with throwaway
# target folders; the real repo's Workspace/ is never touched. POSIX only: the
# Windows junction path is not exercised here.

set -u

SRC_SCRIPT="${LINK_FOLDER_SCRIPT:-Vault/Scripts/link-folder.sh}"
[ -f "$SRC_SCRIPT" ] || { echo "Cannot find $SRC_SCRIPT. Run this from the repo root."; exit 2; }
SRC_SCRIPT="$(cd "$(dirname "$SRC_SCRIPT")" && pwd)/$(basename "$SRC_SCRIPT")"

T=$(mktemp -d "${TMPDIR:-/tmp}/link-folder-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

D="$T/repo"
W="$D/Workspace"
mkdir -p "$D/Vault/Scripts" "$W/Projects" "$W/Chats" "$W/Inbox" "$W/Real Folder" "$T/home/Drive Folder" \
  "$T/targets/Shared Projects/Client A" "$T/targets/rel" "$T/targets/gone"
cp "$SRC_SCRIPT" "$D/Vault/Scripts/"
echo keep > "$W/Real Folder/note.md"
echo keep > "$T/targets/Shared Projects/Client A/brief.md"
echo file > "$T/targets/a-file.txt"

failures=0
passes=0
OUT=""
CODE=0

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

# Run from $T, not the repo, so root detection and relative paths are tested.
run() { OUT=$(cd "$T" && HOME="$T/home" bash "$D/Vault/Scripts/link-folder.sh" "$@" 2>&1); CODE=$?; }

expect() {
  if [ "$CODE" -ne "$2" ]; then bad "$1" "exit $CODE, expected $2: $(printf '%s' "$OUT" | head -1)"; return; fi
  case "$OUT" in *"$3"*) ;; *) bad "$1" "output lacks '$3': $(printf '%s' "$OUT" | head -1)"; return ;; esac
  ok "$1"
}

check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }

# add: happy paths.
run add "$T/targets/Shared Projects" "Shared Projects"
expect "add: absolute path with spaces" 0 "Linked: Workspace/Shared Projects"
check "add: link points at the target" '[ -L "$W/Shared Projects" ] && [ "$(readlink "$W/Shared Projects")" = "$T/targets/Shared Projects" ]'
check "add: contents visible through link" '[ -f "$W/Shared Projects/Client A/brief.md" ]'
check "add: nothing created in an old Work/ folder" '[ ! -e "$D/Work" ]'

run add "~/Drive Folder" Drive
expect "add: ~ expanded" 0 "Linked: Workspace/Drive"
check "add: ~ link resolves to home folder" '[ "$(readlink "$W/Drive")" = "$T/home/Drive Folder" ]'

run add targets/rel Rel
expect "add: relative path" 0 "Linked: Workspace/Rel"
check "add: relative path stored absolute" '[ "$(readlink "$W/Rel")" = "$T/targets/rel" ]'

# add: bad targets.
run add "$T/targets/nope" Nope
expect "add: missing target refused" 1 "couldn't find a folder"
check "add: missing target makes no link" '[ ! -e "$W/Nope" ] && [ ! -L "$W/Nope" ]'

run add "$T/targets/a-file.txt" AFile
expect "add: file target refused" 1 "is a file, not a folder"

run add "$D" Repo
expect "add: repo itself refused" 1 "this vault itself, or a folder inside it"
run add "$D/Vault" Inside
expect "add: folder inside repo refused" 1 "this vault itself, or a folder inside it"
run add "$T" Parent
expect "add: folder containing repo refused" 1 "contains this vault"
check "add: no repo links made" '[ ! -e "$W/Repo" ] && [ ! -e "$W/Inside" ] && [ ! -e "$W/Parent" ]'

# add: name rules.
run add "$T/targets/rel" "Real Folder"
expect "name: existing real folder refused" 1 "already has something called"
check "name: real folder untouched" '[ ! -L "$W/Real Folder" ] && [ "$(cat "$W/Real Folder/note.md")" = keep ] && [ ! -e "$W/Real Folder/rel" ]'
run add "$T/targets/rel" Drive
expect "name: existing link refused" 1 "already has something called"
check "name: nothing written inside existing link" '[ ! -e "$T/home/Drive Folder/rel" ] && [ "$(readlink "$W/Drive")" = "$T/home/Drive Folder" ]'
run add "$T/targets/rel" Projects
expect "name: Projects refused" 1 "reserved"
run add "$T/targets/rel" projects
expect "name: projects (any case) refused" 1 "reserved"
run add "$T/targets/rel" Chats
expect "name: Chats refused" 1 "reserved"
run add "$T/targets/rel" cHaTs
expect "name: chats (any case) refused" 1 "reserved"
run add "$T/targets/rel" Inbox
expect "name: Inbox refused" 1 "reserved"
run add "$T/targets/rel" INBOX
expect "name: inbox (any case) refused" 1 "reserved"
check "name: reserved folders untouched" '[ ! -L "$W/Chats" ] && [ ! -L "$W/Inbox" ] && [ ! -e "$W/Chats/rel" ] && [ ! -e "$W/Inbox/rel" ]'
run add "$T/targets/rel" .
expect "name: . refused" 1 "can't be used as a name"
run add "$T/targets/rel" ..
expect "name: .. refused" 1 "can't be used as a name"
run add "$T/targets/rel" "a/b"
expect "name: slash refused" 1 "can't contain a slash"
run add "$T/targets/rel" 'a\b'
expect "name: backslash refused" 1 "can't contain a slash"
run add "$T/targets/rel" -rf
expect "name: leading dash refused" 1 "can't start with"
check "name: no stray entries in Workspace/" '[ "$(ls -A "$W" | wc -l | tr -d " ")" = 7 ]'

# list, including a broken link.
ln -s "$T/targets/gone" "$W/Gone"
rmdir "$T/targets/gone"
run list
expect "list: shows a link and its target" 0 "Shared Projects → $T/targets/Shared Projects"
expect "list: marks a broken link" 0 "Gone → $T/targets/gone  (broken"
case "$OUT" in *"Real Folder"*) bad "list: skips real folders" "$OUT" ;; *) ok "list: skips real folders" ;; esac
case "$OUT" in *"  Projects"*) bad "list: skips Projects" "$OUT" ;; *) ok "list: skips Projects" ;; esac
case "$OUT" in *"  Chats"*|*"  Inbox"*) bad "list: skips Chats and Inbox" "$OUT" ;; *) ok "list: skips Chats and Inbox" ;; esac

# remove.
run remove "Shared Projects"
expect "remove: link removed" 0 "Removed the link"
check "remove: link gone" '[ ! -e "$W/Shared Projects" ] && [ ! -L "$W/Shared Projects" ]'
check "remove: target contents untouched" '[ "$(cat "$T/targets/Shared Projects/Client A/brief.md")" = keep ]'
run remove Gone
expect "remove: broken link removed" 0 "Removed the link"
check "remove: broken link gone" '[ ! -L "$W/Gone" ]'
run remove "Real Folder"
expect "remove: real folder refused" 1 "real folder, not a link"
check "remove: real folder untouched" '[ -f "$W/Real Folder/note.md" ]'
run remove Missing
expect "remove: missing name refused" 1 "nothing called"
run remove Projects
expect "remove: Projects refused" 1 "reserved"
check "remove: Projects untouched" '[ -d "$W/Projects" ] && [ ! -L "$W/Projects" ]'
run remove inbox
expect "remove: Inbox (any case) refused" 1 "reserved"
check "remove: Inbox untouched" '[ -d "$W/Inbox" ] && [ ! -L "$W/Inbox" ]'

run remove Drive
run remove Rel
run list
expect "list: empty after removing all" 0 "No linked folders"

run
expect "usage: no command shows help" 1 "How to use it"

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
