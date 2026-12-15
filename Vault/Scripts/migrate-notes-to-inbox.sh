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

# A linked Notes/ or Inbox/ (symlink, dangling link, or a Windows junction
# that resolves elsewhere) points at someone's real folder; moving into or out
# of it would change that folder. Refuse before anything moves. An existing
# folder that cannot be resolved counts as a link (fail closed).
if [ -L "$SRC" ] || [ -d "$SRC" ]; then
  ROOT_REAL="$(cd "$PROJECT_ROOT" 2>/dev/null && pwd -P)" || ROOT_REAL=""
  links=""
  for rel in Notes Inbox; do
    p="$PROJECT_ROOT/$rel"
    if [ -L "$p" ] \
      || { [ -d "$p" ] && { [ -z "$ROOT_REAL" ] || [ "$(cd "$p" 2>/dev/null && pwd -P)" != "$ROOT_REAL/$rel" ]; }; }; then
      links="$links
  link: $rel/"
    fi
  done
  if [ -n "$links" ]; then
    echo "Notes → Inbox: skipped, nothing moved. These folders are each a link to another folder:$links
Move their contents by hand, or remove the links, then re-run: bash Vault/Scripts/migrate-notes-to-inbox.sh"
    finish 1
  fi
fi

[ -d "$SRC" ] || exit 0

# Plan 244: Git must say whether Notes/ is tracked before anything moves. Only
# a positive "no Git here" (nothing named .git at the root, and git missing or
# reporting "not a git repository") skips the check; an enclosing repository
# is asked as usual. Any other doubt stops the run, nothing moved.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
git_mode() {
  local err
  if [ -e "$PROJECT_ROOT/.git" ] || [ -L "$PROJECT_ROOT/.git" ]; then echo inspect; return; fi
  # A git that cannot report its version (the macOS developer-tools stub) is absent.
  { command -v git && git --version; } >/dev/null 2>&1 || { echo none; return; }
  if err="$(LC_ALL=C git -C "$PROJECT_ROOT" rev-parse --show-toplevel 2>&1 >/dev/null)"; then echo inspect; return; fi
  case "$err" in *"not a git repository (or any"*) echo none ;; *) echo fail ;; esac
}
GIT_MODE="$(git_mode)"
if [ "$GIT_MODE" != none ]; then
  if [ "$GIT_MODE" != inspect ] || ! ls_out="$(git -C "$PROJECT_ROOT" ls-files -- Notes 2>/dev/null)"; then
    echo "Notes → Inbox: not started. Git could not check Notes/ for tracked files, so nothing moved. Make sure Git works in this folder, then re-run: bash Vault/Scripts/migrate-notes-to-inbox.sh"
    finish 1
  fi
  if [ -n "$ls_out" ]; then
    echo "Notes → Inbox: skipped. Git still tracks files under Notes/, so pull the template update first."
    finish 0
  fi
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
