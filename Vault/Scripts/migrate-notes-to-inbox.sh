#!/usr/bin/env bash

set -u

HOOK="${MIGRATE_NOTES_HOOK:-0}"
[ "${1:-}" = "--hook" ] && HOOK=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SRC="$PROJECT_ROOT/Notes"
DEST="$PROJECT_ROOT/Inbox"

finish() {
  if [ "$HOOK" = "1" ]; then exit 0; fi
  exit "$1"
}

[ -d "$SRC" ] || exit 0

if [ -n "$(git -C "$PROJECT_ROOT" ls-files -- Notes 2>/dev/null)" ]; then
  echo "Notes → Inbox: skipped. Git still tracks files under Notes/, so pull the template update first."
  finish 0
fi

moved=0
clashes=0

move_tree() {
  local entry name target
  if ! mkdir -p "$2" 2>/dev/null; then
    echo "  could not create ${2#$PROJECT_ROOT/}/ — left ${1#$PROJECT_ROOT/}/ in place"
    clashes=$((clashes + 1))
    return
  fi
  for entry in "$1"/* "$1"/.[!.]* "$1"/..?*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    name="${entry##*/}"
    target="$2/$name"
    if [ -d "$entry" ] && [ ! -L "$entry" ] && [ -d "$target" ] && [ ! -L "$target" ]; then
      move_tree "$entry" "$target"
    elif [ -e "$target" ] || [ -L "$target" ]; then
      if [ "$name" = ".DS_Store" ]; then
        rm -f "$entry"
        continue
      fi
      echo "  clash: ${target#$PROJECT_ROOT/} already exists — left ${entry#$PROJECT_ROOT/} in place"
      clashes=$((clashes + 1))
    elif mv -n "$entry" "$target" 2>/dev/null && [ ! -e "$entry" ] && [ ! -L "$entry" ]; then
      moved=$((moved + 1))
    else
      echo "  could not move ${entry#$PROJECT_ROOT/}"
      clashes=$((clashes + 1))
    fi
  done
}

move_tree "$SRC" "$DEST"

find "$SRC" -depth -type d -exec rmdir {} \; 2>/dev/null

if [ -d "$SRC" ]; then
  echo "Notes → Inbox: moved $moved item(s); $clashes left in Notes/. Sort those out by hand, then re-run this script."
  finish 1
fi
echo "Notes → Inbox: moved $moved item(s); Notes/ removed."
finish 0
