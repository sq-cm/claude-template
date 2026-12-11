#!/usr/bin/env bash
# One-off move of a local Projects/ into Work/Projects/ (plan 240-1).
# Checks every entry before moving anything: a clash (same name on both
# sides) stops the run untouched. Entries already moved by an earlier,
# interrupted run are simply gone from Projects/, so a re-run resumes.
# Projects/Template/ is never merged into the tracked Work/Projects/Template/.

set -u

HOOK="${MIGRATE_PROJECTS_HOOK:-0}"
[ "${1:-}" = "--hook" ] && HOOK=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SRC="$PROJECT_ROOT/Projects"
DEST="$PROJECT_ROOT/Work/Projects"
STATE="$PROJECT_ROOT/Vault/Memory/.projects-migration-state"

finish() {
  if [ "$HOOK" = "1" ]; then exit 0; fi
  exit "$1"
}

# report MESSAGE [KEY]: hook mode prints an outcome once, keyed on KEY (default
# MESSAGE), so a re-run with the same result stays quiet. A run that moved
# something always prints. Interactive runs always print.
report() {
  local sig
  if [ "$HOOK" = "1" ]; then
    sig="$(printf '%s\n' "${2-$1}" | cksum | awk '{print $1}')"
    if [ "$(cat "$STATE" 2>/dev/null)" = "$sig" ] && [ "${#moved[@]}" -eq 0 ]; then
      return
    fi
    mkdir -p "${STATE%/*}" 2>/dev/null || true
    printf '%s\n' "$sig" > "$STATE" 2>/dev/null || true
  fi
  printf '%s\n' "$1"
}

moved=()

if [ ! -e "$SRC" ] && [ ! -L "$SRC" ]; then
  rm -f "$STATE" 2>/dev/null
  exit 0
fi

# A link (symlink, or a Windows junction that resolves elsewhere) points at
# someone's real folder; moving its contents would empty that folder.
if [ -L "$SRC" ] || [ -L "$PROJECT_ROOT/Work" ] || [ -L "$DEST" ] \
  || { [ -d "$SRC" ] && [ "$(cd "$SRC" && pwd -P)" != "$(cd "$PROJECT_ROOT" && pwd -P)/Projects" ]; }; then
  report "Projects → Work/Projects: skipped. Projects/ (or Work/Projects/) is a link to another folder, so nothing was moved. Move its contents by hand, or remove the link."
  finish 1
fi

[ -d "$SRC" ] || exit 0

if [ -n "$(git -C "$PROJECT_ROOT" ls-files -- Projects 2>/dev/null)" ]; then
  report "Projects → Work/Projects: skipped. Git still tracks files under Projects/, so pull the template update first."
  finish 0
fi

# OS noise files: deleted, never moved or counted as a clash.
is_noise() {
  case "$1" in .DS_Store|Thumbs.db|desktop.ini) return 0 ;; esac
  return 1
}

entries=()
clashes=()
stray=()
template_left=0
for entry in "$SRC"/* "$SRC"/.[!.]* "$SRC"/..?*; do
  [ -e "$entry" ] || [ -L "$entry" ] || continue
  name="${entry##*/}"
  if [ "$name" = "Template" ]; then
    template_left=1
    continue
  fi
  if is_noise "$name" && [ -f "$entry" ] && [ ! -L "$entry" ]; then
    stray+=("$entry")
    continue
  fi
  if [ -e "$DEST/$name" ] || [ -L "$DEST/$name" ]; then
    clashes+=("$name")
    continue
  fi
  entries+=("$name")
done

if [ "${#clashes[@]}" -gt 0 ]; then
  msg="Projects → Work/Projects: stopped, nothing moved. These names exist in both Projects/ and Work/Projects/:"
  for name in "${clashes[@]}"; do msg="$msg
  clash: $name"; done
  report "$msg
Rename or merge them by hand, then re-run: bash Vault/Scripts/migrate-projects-to-work.sh"
  finish 1
fi

for entry in ${stray[@]+"${stray[@]}"}; do rm -f "$entry"; done

# A leftover Template/ holding only noise files, .keep files and empty folders
# is scaffolding, not work: clear it file by file. Anything else keeps it.
TPL="$SRC/Template"
if [ "$template_left" = "1" ] && [ -d "$TPL" ] && [ ! -L "$TPL" ] \
  && [ -z "$(find "$TPL" ! -type d ! \( -type f \( -name .keep -o -name .DS_Store -o -name Thumbs.db -o -name desktop.ini \) \) -print 2>/dev/null | head -1)" ]; then
  find "$TPL" -type f \( -name .keep -o -name .DS_Store -o -name Thumbs.db -o -name desktop.ini \) -exec rm -f {} + 2>/dev/null
  find "$TPL" -depth -type d -exec rmdir {} \; 2>/dev/null
  [ -e "$TPL" ] || template_left=0
fi

if [ "${#entries[@]}" -gt 0 ] && ! mkdir -p "$DEST" 2>/dev/null; then
  report "Projects → Work/Projects: could not create Work/Projects/, so nothing was moved."
  finish 1
fi

failed=()
for name in ${entries[@]+"${entries[@]}"}; do
  if mv -n "$SRC/$name" "$DEST/$name" 2>/dev/null && [ ! -e "$SRC/$name" ] && [ ! -L "$SRC/$name" ]; then
    moved+=("$name")
  else
    failed+=("$name")
  fi
done

rmdir "$SRC" 2>/dev/null

# The tail is what is still left to sort out; it keys the hook-mode dedupe.
tail=""
if [ "${#failed[@]}" -gt 0 ]; then
  for name in "${failed[@]}"; do tail="$tail
  could not move: $name"; done
  tail="$tail
Close anything using those folders, then re-run: bash Vault/Scripts/migrate-projects-to-work.sh"
fi
if [ "$template_left" = "1" ]; then
  tail="$tail
Left Projects/Template/ in place: it is an old copy, and the template now lives in Work/Projects/Template/. Delete Projects/Template/ once you've checked nothing in it is yours."
fi

msg="Projects → Work/Projects:"
if [ "${#moved[@]}" -gt 0 ]; then
  msg="$msg moved ${#moved[@]} item(s):"
  for name in "${moved[@]}"; do msg="$msg
  moved: $name"; done
else
  msg="$msg nothing to move."
fi

if [ ! -e "$SRC" ]; then
  rm -f "$STATE" 2>/dev/null
  if [ "${#moved[@]}" -gt 0 ] || [ "$HOOK" != "1" ]; then
    printf '%s\n' "$msg
Projects/ removed."
  fi
  finish 0
fi

report "$msg$tail" "$tail"
[ "${#failed[@]}" -gt 0 ] && finish 1
finish 0
