#!/usr/bin/env bash
# One-off move of the old root folders into Workspace/ (plan 241).
#   Projects/*                          -> Workspace/Projects/
#   Work/*  (Work/Projects/* included)  -> Workspace/          (links moved as links)
#   Chats/*                             -> Workspace/Chats/
#   Inbox/Personal/*, Inbox/Team/*, Inbox/*  -> Workspace/Inbox/   (flat)
# Every clash is checked before anything moves (an existing target, or two
# sources landing on one name, compared case-folded): any clash stops the run
# untouched. Old folders are removed only after every move succeeded. Entries
# moved by an interrupted run are gone from the old folder, so a re-run resumes.
# Projects/Template/ and Work/Projects/Template/ are never moved: git owns the
# template, now at Workspace/Projects/Template/. Git also moves the tracked
# READMEs; while any are still tracked under an old folder, nothing moves.

set -u

HOOK="${MIGRATE_WORKSPACE_HOOK:-0}"
[ "${1:-}" = "--hook" ] && HOOK=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
ROOT_REAL="$(cd "$PROJECT_ROOT" && pwd -P)"
WS="Workspace"
STATE="$PROJECT_ROOT/Vault/Memory/.workspace-migration-state"
RERUN="bash Vault/Scripts/migrate-to-workspace.sh"

finish() {
  if [ "$HOOK" = "1" ]; then exit 0; fi
  exit "$1"
}

moved=()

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

exists() { [ -e "$PROJECT_ROOT/$1" ] || [ -L "$PROJECT_ROOT/$1" ]; }
is_dir() { [ -d "$PROJECT_ROOT/$1" ] && [ ! -L "$PROJECT_ROOT/$1" ]; }
fold() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# OS noise files: never moved or counted as a clash; deleted only when the
# folder holding them is removed.
is_noise() {
  case "$1" in .DS_Store|Thumbs.db|desktop.ini|$'Icon\r') return 0 ;; esac
  return 1
}

OLD_ROOTS="Projects Work Chats Inbox"
any_old() {
  local r
  for r in $OLD_ROOTS; do exists "$r" && return 0; done
  return 1
}

if ! any_old; then
  rm -f "$STATE" 2>/dev/null
  exit 0
fi

# Guards at every level the script walks. A link (symlink, or a Windows
# junction that resolves elsewhere) points at someone's real folder; moving
# its contents would empty that folder.
WALKED="Projects Work Work/Projects Chats Inbox Inbox/Personal Inbox/Team"
links=()
for rel in $WALKED $WS $WS/Projects $WS/Chats $WS/Inbox; do
  exists "$rel" || continue
  if [ -L "$PROJECT_ROOT/$rel" ] \
    || { [ -d "$PROJECT_ROOT/$rel" ] && [ "$(cd "$PROJECT_ROOT/$rel" && pwd -P)" != "$ROOT_REAL/$rel" ]; }; then
    links+=("$rel")
  fi
done
if [ "${#links[@]}" -gt 0 ]; then
  msg="Workspace move: skipped, nothing moved. These folders are each a link to another folder:"
  for rel in "${links[@]}"; do msg="$msg
  link: $rel/"; done
  report "$msg
Move their contents by hand, or remove the links, then re-run: $RERUN"
  finish 1
fi

# Plan 244: Git must say whether each walked folder is tracked before anything
# moves. Only a positive "no Git here" (nothing named .git at the root, and
# git missing or reporting "not a git repository") skips the check; an
# enclosing repository is asked as usual. A failed check on any folder, even
# after earlier ones passed, stops the run with nothing moved.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE
git_mode() {
  local err
  if exists .git; then echo inspect; return; fi
  # A git that cannot report its version (the macOS developer-tools stub) is absent.
  { command -v git && git --version; } >/dev/null 2>&1 || { echo none; return; }
  if err="$(LC_ALL=C git -C "$PROJECT_ROOT" rev-parse --show-toplevel 2>&1 >/dev/null)"; then echo inspect; return; fi
  case "$err" in *"not a git repository (or any"*) echo none ;; *) echo fail ;; esac
}
GIT_MODE="$(git_mode)"
tracked=()
unchecked=""
for rel in $WALKED; do
  is_dir "$rel" || continue
  [ "$GIT_MODE" = none ] && continue
  if [ "$GIT_MODE" != inspect ] || ! ls_out="$(git -C "$PROJECT_ROOT" ls-files -- "$rel" 2>/dev/null)"; then
    unchecked="$rel"
    break
  fi
  [ -n "$ls_out" ] && tracked+=("$rel/")
done
if [ -n "$unchecked" ]; then
  report "Workspace move: not started. Git could not check $unchecked/ for tracked files, so nothing moved. Make sure Git works in this folder, then re-run: $RERUN"
  finish 1
fi
if [ "${#tracked[@]}" -gt 0 ]; then
  report "Workspace move: skipped. Git still tracks files under ${tracked[*]}, so pull the template update first."
  finish 0
fi

# Plan every move: SRCS[i] -> DESTS[i], both relative to the repo root.
SRCS=()
DESTS=()
noise=()
templates=()

plan_dir() { # plan_dir FROM TO [SKIP...]: plan each entry of FROM into TO
  local from="$1" to="$2" entry name skip
  shift 2
  for entry in "$PROJECT_ROOT/$from"/* "$PROJECT_ROOT/$from"/.[!.]* "$PROJECT_ROOT/$from"/..?*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    name="${entry##*/}"
    for skip in "$@"; do [ "$name" = "$skip" ] && continue 2; done
    if [ "$name" = "Template" ] && [ "$to" = "$WS/Projects" ]; then
      templates+=("$from/Template")
      continue
    fi
    if is_noise "$name" && [ -f "$entry" ] && [ ! -L "$entry" ]; then
      noise+=("$from/$name")
      continue
    fi
    SRCS+=("$from/$name")
    DESTS+=("$to/$name")
  done
}

is_dir Projects && plan_dir Projects "$WS/Projects"
if is_dir Work; then
  if is_dir Work/Projects; then
    plan_dir Work "$WS" Projects
    plan_dir Work/Projects "$WS/Projects"
  else
    plan_dir Work "$WS"
  fi
fi
is_dir Chats && plan_dir Chats "$WS/Chats"
if is_dir Inbox; then
  skips=()
  for sub in Personal Team; do
    if is_dir "Inbox/$sub"; then
      skips+=("$sub")
      plan_dir "Inbox/$sub" "$WS/Inbox"
    fi
  done
  plan_dir Inbox "$WS/Inbox" ${skips[@]+"${skips[@]}"}
fi

# Clash check. Taken holds the case-folded names already claimed: what is in
# the Workspace folders now, the three folders the move fills, and each
# planned target in turn.
taken="
projects
chats
inbox
"
for rel in $WS $WS/Projects $WS/Chats $WS/Inbox; do
  is_dir "$rel" || continue
  for entry in "$PROJECT_ROOT/$rel"/* "$PROJECT_ROOT/$rel"/.[!.]* "$PROJECT_ROOT/$rel"/..?*; do
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    is_noise "${entry##*/}" && continue
    taken="$taken$(fold "${entry#"$PROJECT_ROOT/$WS/"}")
"
  done
done

clashes=()
planned="
"
i=0
while [ "$i" -lt "${#SRCS[@]}" ]; do
  key="$(fold "${DESTS[$i]#"$WS/"}")"
  case "$planned" in
    *"
$key
"*)
      j=0
      while [ "$j" -lt "$i" ]; do
        if [ "$(fold "${DESTS[$j]}")" = "$(fold "${DESTS[$i]}")" ]; then
          clashes+=("${SRCS[$j]} and ${SRCS[$i]} would both become ${DESTS[$i]}")
          break
        fi
        j=$((j + 1))
      done
      ;;
    *)
      case "$taken" in
        *"
$key
"*) clashes+=("${SRCS[$i]}: ${DESTS[$i]%/*}/ already holds that name") ;;
      esac
      ;;
  esac
  planned="$planned$key
"
  i=$((i + 1))
done

if [ "${#clashes[@]}" -gt 0 ]; then
  msg="Workspace move: stopped, nothing moved. These names clash (names that differ only in case count as the same):"
  for c in "${clashes[@]}"; do msg="$msg
  clash: $c"; done
  report "$msg
Rename or merge them by hand, then re-run: $RERUN"
  finish 1
fi

if [ "${#SRCS[@]}" -gt 0 ]; then
  for rel in $WS/Projects $WS/Chats $WS/Inbox; do
    if ! mkdir -p "$PROJECT_ROOT/$rel" 2>/dev/null; then
      report "Workspace move: could not create $rel/, so nothing was moved."
      finish 1
    fi
  done
fi

failed=()
i=0
while [ "$i" -lt "${#SRCS[@]}" ]; do
  src="$PROJECT_ROOT/${SRCS[$i]}"
  dest="$PROJECT_ROOT/${DESTS[$i]}"
  # Never move onto an existing name: mv would nest a folder inside it. The
  # clash check misses names that differ only by non-ASCII case or Unicode form.
  if [ ! -e "$dest" ] && [ ! -L "$dest" ] && mv -n "$src" "$dest" 2>/dev/null && [ ! -e "$src" ] && [ ! -L "$src" ]; then
    moved+=("${SRCS[$i]} -> ${DESTS[$i]}")
  else
    failed+=("${SRCS[$i]}")
  fi
  i=$((i + 1))
done

# Cleanup, only once every move succeeded. A leftover Template/ holding only
# noise files, .keep files and empty folders is scaffolding, not work: clear
# it file by file. Anything else keeps it, and its old folder with it.
template_left=()
if [ "${#failed[@]}" -eq 0 ]; then
  for tpl in ${templates[@]+"${templates[@]}"}; do
    T="$PROJECT_ROOT/$tpl"
    if [ -d "$T" ] && [ ! -L "$T" ] \
      && [ -z "$(find "$T" ! -type d ! \( -type f \( -name .keep -o -name .DS_Store -o -name Thumbs.db -o -name desktop.ini -o -name $'Icon\r' \) \) -print 2>/dev/null | head -1)" ]; then
      find "$T" -type f \( -name .keep -o -name .DS_Store -o -name Thumbs.db -o -name desktop.ini -o -name $'Icon\r' \) -exec rm -f {} + 2>/dev/null
      find "$T" -depth -type d -exec rmdir {} \; 2>/dev/null
    fi
    { [ -e "$T" ] || [ -L "$T" ]; } && template_left+=("$tpl")
  done
  for entry in ${noise[@]+"${noise[@]}"}; do rm -f "$PROJECT_ROOT/$entry"; done
  for rel in Inbox/Personal Inbox/Team Inbox Work/Projects Work Projects Chats; do
    is_dir "$rel" && rmdir "$PROJECT_ROOT/$rel" 2>/dev/null
  done
fi

# The tail is what is still left to sort out; it keys the hook-mode dedupe.
tail=""
if [ "${#failed[@]}" -gt 0 ]; then
  for rel in "${failed[@]}"; do tail="$tail
  could not move: $rel"; done
  tail="$tail
Nothing old was removed. Close anything using those items, then re-run: $RERUN"
fi
for tpl in ${template_left[@]+"${template_left[@]}"}; do
  tail="$tail
Left $tpl/ in place: it is an old copy, and the template now lives in $WS/Projects/Template/. Delete $tpl/ once you've checked nothing in it is yours."
done

msg="Workspace move:"
if [ "${#moved[@]}" -gt 0 ]; then
  msg="$msg moved ${#moved[@]} item(s):"
  for m in "${moved[@]}"; do msg="$msg
  moved: $m"; done
else
  msg="$msg nothing to move."
fi

if ! any_old; then
  rm -f "$STATE" 2>/dev/null
  if [ "${#moved[@]}" -gt 0 ] || [ "$HOOK" != "1" ]; then
    printf '%s\n' "$msg
Old folders removed."
  fi
  finish 0
fi

report "$msg$tail" "$tail"
[ "${#failed[@]}" -gt 0 ] && finish 1
finish 0
