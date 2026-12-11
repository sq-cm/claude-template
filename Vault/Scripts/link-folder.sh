#!/usr/bin/env bash
# Link outside folders into Workspace/ (plans 240-2, 241). Backs the /link-folder skill.
#   bash Vault/Scripts/link-folder.sh add <path> <name>
#   bash Vault/Scripts/link-folder.sh list
#   bash Vault/Scripts/link-folder.sh remove <name>
# Safety: the target must be an existing folder outside the repo; a name that
# already exists in Workspace/ is never reused; remove deletes only a link, never a
# real folder and never anything inside the linked folder.
# macOS/Linux use symlinks. Windows (Git Bash) uses junctions; that path is
# untested.

set -u

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd -P)"
WORKSPACE="$PROJECT_ROOT/Workspace"

case "$(uname -s 2>/dev/null)" in
  MINGW*|MSYS*|CYGWIN*) OS=win ;;
  Darwin*) OS=mac ;;
  *) OS=posix ;;
esac

say()    { printf '%s\n' "$1"; }
refuse() { say "$1"; exit 1; }

usage() {
  say "How to use it:"
  say "  bash Vault/Scripts/link-folder.sh add \"<folder path>\" \"<name>\""
  say "  bash Vault/Scripts/link-folder.sh list"
  say "  bash Vault/Scripts/link-folder.sh remove \"<name>\""
  exit 1
}

winpath() { cygpath -w "$1" 2>/dev/null || printf '%s' "$1"; }

# macOS and Windows treat upper and lower case as the same in paths.
fold() {
  if [ "$OS" = posix ]; then printf '%s' "$1"; else printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; fi
}

# is_link PATH: a symlink, or (Windows) a junction that resolves elsewhere.
is_link() {
  [ -L "$1" ] && return 0
  [ "$OS" = win ] && [ -d "$1" ] && [ "$(cd "$1" && pwd -P)" != "$(cd "$WORKSPACE" && pwd -P)/${1##*/}" ] && return 0
  return 1
}

link_target() {
  readlink "$1" 2>/dev/null || { [ -d "$1" ] && (cd "$1" && pwd -P); }
}

check_name() {
  local name="$1"
  case "$name" in
    "") refuse "Please give the link a name, for example \"Shared Projects\"." ;;
    .|..) refuse "\"$name\" can't be used as a name. Please pick a normal name, for example \"Shared Projects\"." ;;
    -*) refuse "A name can't start with \"-\". Please pick another name." ;;
    */*|*\\*) refuse "A name can't contain a slash (/ or \\). Please pick a single name, for example \"Shared Projects\"." ;;
  esac
  case "$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]')" in
    projects|chats|inbox) refuse "\"$name\" is reserved for the vault's own Projects, Chats and Inbox folders. Please pick another name." ;;
  esac
  return 0
}

cmd_add() {
  local path="$1" name="$2" target root t
  check_name "$name"

  case "$path" in
    "~") path="$HOME" ;;
    "~/"*) path="$HOME/${path#\~/}" ;;
  esac

  if [ "$OS" = win ]; then
    case "$path" in
      '\\'*|//*)
        say "\"$path\" is a network folder. Windows can only link it with a command that needs admin rights or Developer Mode turned on."
        say "To do it yourself, open Command Prompt as administrator and run:"
        say "  mklink /D \"$(winpath "$WORKSPACE")\\$name\" \"$path\""
        exit 1 ;;
    esac
  fi

  [ -e "$path" ] || refuse "I couldn't find a folder at \"$path\". Please check the path and try again."
  [ -d "$path" ] || refuse "\"$path\" is a file, not a folder. Only folders can be linked."

  target="$(cd "$path" 2>/dev/null && pwd -P)" || refuse "I couldn't open \"$path\". Please check you have access to it."
  root="$(fold "$PROJECT_ROOT")"
  t="$(fold "${target%/}")"
  case "$t/" in
    "$root/"*) refuse "\"$path\" is this vault itself, or a folder inside it. Only folders outside the vault can be linked." ;;
  esac
  case "$root/" in
    "$t/"*) refuse "\"$path\" contains this vault. Linking it would loop back on itself, so please pick a folder outside the vault." ;;
  esac

  mkdir -p "$WORKSPACE" || refuse "I couldn't create the Workspace folder."
  if [ -e "$WORKSPACE/$name" ] || [ -L "$WORKSPACE/$name" ]; then
    refuse "Workspace/ already has something called \"$name\". Nothing was changed. Please pick another name, or remove the old link first."
  fi

  if [ "$OS" = win ]; then
    cmd //c mklink //J "$(winpath "$WORKSPACE/$name")" "$(winpath "$target")" >/dev/null \
      || refuse "Windows couldn't create the link. Nothing else was changed."
  else
    ln -s "$target" "$WORKSPACE/$name" || refuse "I couldn't create the link. Nothing else was changed."
  fi

  say "Linked: Workspace/$name → $target"
  say "Edits made through Workspace/$name change the real folder. The link stays on this computer only and git ignores it."
}

cmd_list() {
  local entry name found=0
  [ -d "$WORKSPACE" ] || { say "No linked folders in Workspace/ yet."; return 0; }
  shopt -s nullglob dotglob
  for entry in "$WORKSPACE"/*; do
    name="${entry##*/}"
    case "$name" in Projects|Chats|Inbox) continue ;; esac
    is_link "$entry" || continue
    found=1
    if [ -e "$entry" ]; then
      say "  $name → $(link_target "$entry")"
    else
      say "  $name → $(link_target "$entry")  (broken: that folder can't be found)"
    fi
  done
  [ "$found" = 1 ] || say "No linked folders in Workspace/ yet."
  return 0
}

cmd_remove() {
  local name="$1" link
  check_name "$name"
  link="$WORKSPACE/$name"
  if [ ! -e "$link" ] && [ ! -L "$link" ]; then
    refuse "There's nothing called \"$name\" in Workspace/. Run list to see your links."
  fi
  is_link "$link" || refuse "Workspace/$name is a real folder, not a link, so I left it alone. Nothing was changed."

  if [ "$OS" = win ]; then
    cmd //c rmdir "$(winpath "$link")" >/dev/null || refuse "Windows couldn't remove the link. Nothing else was changed."
  else
    rm -- "$link" || refuse "I couldn't remove the link. Nothing else was changed."
  fi
  say "Removed the link Workspace/$name. The folder it pointed to hasn't been touched."
}

case "${1:-}" in
  add)    [ "$#" -eq 3 ] || usage; cmd_add "$2" "$3" ;;
  list)   [ "$#" -eq 1 ] || usage; cmd_list ;;
  remove) [ "$#" -eq 2 ] || usage; cmd_remove "$2" ;;
  *) usage ;;
esac
