#!/usr/bin/env bash
# Exit codes:
#   0 success (rebase clean)      5 dirty working tree
#   1 unexpected failure,         6 fetch failed
#     or Git inspection failed
#   2 not a git repository        7 main could not be updated safely
#   3 local/main (or main) missing 8 rebase conflict (left mid-rebase)
#   4 rebase/merge already in progress
#   9 already up to date
#  10 not on local/main (unattended mode only)
#  11 another update holds the lock (nothing changed)
# Exit 5 also covers a persona file whose model choice cannot be lifted for the
# rebase because it has other local edits (nothing moved).
# INT, TERM and HUP release the lock and exit 130, 143 and 129.
#
# State file, written only while the lock is held: a one-hour retry that keeps
# the previous origin before the fetch, replaced by the fetched origin with the
# daily window on exit 0, 5, 7, 8, 9 or 10. A manual run that stops on a dirty
# tree does so before the fetch and writes nothing.

set -u

UNATTENDED=false
[ "${1:-}" = "--unattended" ] && UNATTENDED=true

STATE_FILE="Vault/Memory/.update-check-state"
ORIGIN_SHA=""
# Per-clone persona model choices (plan 242); a clone without it skips them.
MODEL_CHOICES="Vault/Scripts/model-choices.sh"

fail() {
  code="$1"
  shift
  for line in "$@"; do
    printf '%s\n' "$line"
  done
  exit "$code"
}

inspection_failed() {
  fail 1 "Unexpected failure: '$1' did not give a usable answer, so /update cannot tell what needs updating. No branch was moved." \
    "Re-run /update. If this persists and looks like local repo corruption, try: git fetch --refetch origin"
}

# startup_failed <git command>: main has moved, but local/main has not.
startup_failed() {
  fail 1 "Unexpected failure: '$1' could not start, so the update is only half done: main has the new template, but local/main is unchanged." \
    "Another git process may be running. Check for one and let it finish, then re-run /update to complete the update." \
    "If it fails again, run '$1' yourself to see git's own error message."
}

# count_commits <range>: fails unless git succeeds and prints a plain number.
count_commits() {
  local n
  n="$(git rev-list --count "$1" 2>/dev/null)" || return 1
  case "$n" in ''|*[!0-9]*) return 1 ;; esac
  printf '%s\n' "$n"
}

# stamp_state <origin> [retry_after]: without retry_after the next check is daily.
stamp_state() {
  mkdir -p "Vault/Memory" 2>/dev/null || true
  {
    printf 'last_check=%s\n' "$(date +%s 2>/dev/null || echo 0)"
    printf 'last_seen_origin=%s\n' "$1"
    [ -z "${2:-}" ] || printf 'retry_after=%s\n' "$2"
  } > "$STATE_FILE" 2>/dev/null || true
}

stamp_retry() {
  stamp_state "$PREV_ORIGIN" 3600
}

# stop_if_dirty: exit 5 if the working tree has uncommitted changes.
stop_if_dirty() {
  local dirty
  dirty="$(git status --porcelain 2>/dev/null)" || { stamp_retry; inspection_failed "git status"; }
  [ -n "$dirty" ] || return 0
  echo "You have uncommitted changes. Commit or stash them before updating, then re-run /update."
  echo ""
  echo "$dirty" | head -20
  echo ""
  case "$dirty" in
    *".vscode/settings.json"*)
      echo "Note: .vscode/settings.json was edited by an older onboarding step (retired by plan 185). If 'git diff -- .vscode/settings.json' shows only a \"git.enabled\" line, clear it with: git checkout -- .vscode/settings.json"
      ;;
  esac
  echo "Note: if a file shows as modified here but 'git diff -- <file>' is empty, it is a Google Drive sync phantom — clear it with: git checkout -- <file>"
  exit 5
}

# fast_forward_main: move main to the verified commit. Moving only the ref of a
# checked-out branch would leave its index and files behind, so a main checked
# out here is merged, and one checked out in another worktree is refused.
fast_forward_main() {
  local worktrees
  if [ "$(git symbolic-ref --short -q HEAD 2>/dev/null)" = "main" ]; then
    git merge --ff-only "$ORIGIN_SHA" >/dev/null 2>&1
    return
  fi
  worktrees="$(git worktree list --porcelain 2>/dev/null)" || return 1
  if printf '%s\n' "$worktrees" | grep -qx 'branch refs/heads/main'; then return 1; fi
  git merge-base --is-ancestor "$OLD_MAIN" "$ORIGIN_SHA" 2>/dev/null \
    && git update-ref -m "update.sh: fast-forward" refs/heads/main "$ORIGIN_SHA" "$OLD_MAIN" 2>/dev/null
}

# One update at a time, manual or automatic. The lock is a Git ref pointing at a
# blob of token, pid and epoch. Linked worktrees share it, and every change names
# the value it replaces, so git refuses a takeover or a release that would remove
# another run's lock.
LOCK_REF="refs/vault/update-lock"
LOCK_ID=""

read_lock() {
  LOCK_SEEN="$(git rev-parse -q --verify "$LOCK_REF" 2>/dev/null)" || LOCK_SEEN=""
}

# lock_held: the lock in LOCK_SEEN may not be taken over. An unreadable one may
# be. A readable one is held for an hour, then for as long as its owner runs.
lock_held() {
  local blob epoch
  [ -n "$LOCK_SEEN" ] || return 1
  blob="$(git cat-file blob "$LOCK_SEEN" 2>/dev/null)" || return 1
  LOCK_PID="$(printf '%s\n' "$blob" | sed -n 's/^pid=//p')"
  epoch="$(printf '%s\n' "$blob" | sed -n 's/^epoch=//p')"
  case "$LOCK_PID" in ''|*[!0-9]*) return 1 ;; esac
  case "$epoch" in ''|*[!0-9]*) return 1 ;; esac
  # 10# because $(( )) reads a leading zero as octal.
  [ "$(($(date +%s 2>/dev/null || echo 0) - 10#$epoch))" -ge 3600 ] || return 0
  # Git Bash PIDs are not Windows PIDs, so only the age counts there.
  if command -v cygpath >/dev/null 2>&1; then return 1; fi
  # Match the command too: after a reboot the PID can belong to anything.
  # -ww stops ps cutting a long path short.
  case "$(ps -ww -p "$LOCK_PID" -o args= 2>/dev/null)" in *update.sh*) return 0 ;; esac
  return 1
}

take_lock() {
  local try git_error=""
  for try in 1 2 last-look; do
    read_lock
    if [ -n "$LOCK_ID" ] && [ "$LOCK_SEEN" = "$LOCK_ID" ]; then return 0; fi
    if lock_held; then
      LOCK_ID=""
      fail 11 "Another template update is already running in this vault (process $LOCK_PID), so this run changed nothing." \
        "Run /update again in a few minutes." \
        "If it still says this after an hour and no update is running, you can clear the lock yourself in a terminal: git update-ref -d $LOCK_REF $LOCK_SEEN"
    fi
    [ "$try" != last-look ] || break
    if [ -z "$LOCK_ID" ]; then
      LOCK_ID="$(printf 'token=%s\npid=%s\nepoch=%s\n' "$$-$RANDOM$RANDOM" "$$" "$(date +%s 2>/dev/null || echo 0)" | git hash-object -w --stdin 2>/dev/null)" || LOCK_ID=""
      [ -n "$LOCK_ID" ] || { git_error="git hash-object could not write to the repository"; continue; }
    fi
    # An empty LOCK_SEEN means the ref must not exist yet.
    git_error="$(git update-ref "$LOCK_REF" "$LOCK_ID" "$LOCK_SEEN" 2>&1)" && return 0
  done
  LOCK_ID=""
  fail 1 "Unexpected failure: could not take the update lock, so this run changed nothing. No other update was found running." \
    "Git's error: $git_error" \
    "Re-run /update. If it fails again and no other git process is running, delete the files whose names start with 'update-lock' in $COMMON_DIR/refs/vault, then re-run /update."
}

# finish_run: the EXIT trap, so a run cannot end on one of these codes without
# the daily stamp. ORIGIN_SHA is empty until the fetch has succeeded.
finish_run() {
  local code=$?
  trap '' INT TERM HUP
  case "$code" in
    0|5|7|8|9|10) [ -z "$ORIGIN_SHA" ] || stamp_state "$ORIGIN_SHA" ;;
  esac
  reapply_choices
  release_lock
}

# reapply_choices: put this clone's model choices back on every exit. On 8
# (rebase left open) apply is a no-op, so git rebase --abort still works; the
# next session's hook re-applies once the rebase is finished. Only a run
# holding the lock does it: without the lock another run may be mid-rebase with
# the choices lifted. A failure is reported but does not change the exit code.
reapply_choices() {
  local out rc=0
  [ -n "$LOCK_ID" ] && [ -f "$MODEL_CHOICES" ] || return 0
  # stderr too: the SessionStart hook drops update.sh's stderr.
  out="$(bash "$MODEL_CHOICES" apply 2>&1)" || rc=$?
  [ -z "$out" ] || printf '%s\n' "$out"
  [ "$rc" -eq 0 ] || echo "Your persona model choices could not be re-applied (model-choices.sh exit $rc), so the template's models are in use. Fix the line named above if there is one, then run: bash $MODEL_CHOICES apply"
}

release_lock() {
  [ -n "$LOCK_ID" ] || return 0
  git update-ref -d "$LOCK_REF" "$LOCK_ID" 2>/dev/null && return 0
  read_lock
  [ "$LOCK_SEEN" = "$LOCK_ID" ] || return 0
  if git update-ref -d "$LOCK_REF" "$LOCK_ID" 2>/dev/null; then
    echo "The update lock was released on the second try. Nothing to do."
  else
    echo "This run has finished, but its update lock could not be released, so /update will report another update running for up to an hour."
    echo "To clear it now, run: git update-ref -d $LOCK_REF $LOCK_ID"
  fi
}

TOPLEVEL="$(git rev-parse --show-toplevel 2>/dev/null)"
if [ -z "$TOPLEVEL" ]; then
  fail 2 "Not a git repository — /update cannot run."
fi
cd "$TOPLEVEL" || fail 1 "Could not cd to repo root: $TOPLEVEL"

GITDIR="$(git rev-parse --git-dir 2>/dev/null)"
if [ -z "$GITDIR" ]; then
  fail 1 "Could not resolve .git directory."
fi
COMMON_DIR="$(git rev-parse --git-common-dir 2>/dev/null)" || COMMON_DIR="$GITDIR"

# Nothing above this line writes, and nothing below it runs without the lock.
trap finish_run EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
trap 'exit 129' HUP
take_lock
# Drive leaves "update-lock 2" copies beside the lock, and git fetch aborts on
# them. A ref name cannot contain a space, so these are never a real lock.
rm -f "$COMMON_DIR/refs/vault/update-lock"*" "* 2>/dev/null || true
# It can also copy the whole folder, as "vault 2". Remove such a copy only if
# it is a real folder holding nothing but update-lock files. find prints
# whatever else is there, or its own error, and either one keeps the folder.
for copy in "$COMMON_DIR/refs/vault "[0-9]*; do
  case "${copy##*/vault }" in *[!0-9]*) continue ;; esac
  [ -d "$copy" ] && [ ! -L "$copy" ] || continue
  [ -z "$(find "$copy" -mindepth 1 \( ! -type f -o ! -name update-lock ! -name 'update-lock [0-9]*' -o -name 'update-lock *[!0-9]*' \) 2>&1)" ] || continue
  rm -f "$copy/update-lock" "$copy/update-lock "[0-9]* 2>/dev/null
  rmdir "$copy" 2>/dev/null || true
done

# Drive for desktop drops the git hooks' exec bit; restore it on every run (plan 154).
chmod +x .githooks/pre-commit .githooks/pre-push 2>/dev/null || true

if [ -d "$GITDIR/rebase-merge" ] || [ -d "$GITDIR/rebase-apply" ] || [ -f "$GITDIR/MERGE_HEAD" ]; then
  fail 4 "A rebase or merge is already in progress. Resolve it (git rebase --continue / --abort, or git merge --continue / --abort) before re-running /update."
fi

if ! git rev-parse --verify local/main >/dev/null 2>&1 || ! git rev-parse --verify main >/dev/null 2>&1; then
  fail 3 "local/main branch not found. Run /onboard first to set up the two-branch model, then re-run /update."
fi

PREV_ORIGIN="$(sed -n 's/^last_seen_origin=//p' "$STATE_FILE" 2>/dev/null | head -1)"
PREV_ORIGIN="${PREV_ORIGIN%$'\r'}"

# A run that hangs, fails or is killed from here on is retried after an hour.
if [ "$UNATTENDED" = "true" ]; then stamp_retry; fi

if [ -f "Vault/Scripts/git-dfs-guard.sh" ]; then
  DFS_OUT="$(bash Vault/Scripts/git-dfs-guard.sh 2>&1)"
  # The SessionStart hook picks the guard's lines out by this prefix.
  [ -z "$DFS_OUT" ] || printf '%s\n' "$DFS_OUT" | LC_ALL=C sed -e 's/^git-dfs-guard: //' -e 's/^/git-dfs-guard: /'
fi

if [ "$UNATTENDED" != "true" ]; then
  stop_if_dirty
  stamp_retry
fi

# Bounded-hang fetch — same speed floor as the SessionStart hook's own fetch
# (which runs only when this script is missing), so an
# unreachable origin fails in seconds instead of stalling a session start.
# The fetch also refuses to prompt, because /update is run by the agent
# without a terminal as well as by the hook. GIT_TERMINAL_PROMPT=0
# makes git fail instead of asking, GCM_INTERACTIVE does the same for Git
# Credential Manager on Windows (`never` is GCM's legacy spelling, still
# accepted), and an empty GIT_ASKPASS stops git calling any askpass pop-up
# helper (GIT_ASKPASS, core.askPass or SSH_ASKPASS; this comes from git's
# prompt.c, not its docs); saved-credential helpers still answer. For an SSH remote, BatchMode with a
# ConnectTimeout makes ssh fail instead of prompting. The user's own ssh
# command (GIT_SSH_COMMAND, else core.sshCommand) is kept and only extended.
# A plink or TortoisePlink command is left untouched because plink rejects
# OpenSSH -o options (plink(1) lists no -o), and a user who sets only GIT_SSH keeps that program
# because GIT_SSH_COMMAND is then not exported at all, since git would let it
# override GIT_SSH.
FETCH_SSH="${GIT_SSH_COMMAND:-$(git config --get core.sshCommand 2>/dev/null || true)}"
case "$FETCH_SSH" in
  *[Pp][Ll][Ii][Nn][Kk]*) ;;
  "") [ -n "${GIT_SSH:-}" ] || FETCH_SSH="ssh -o BatchMode=yes -o ConnectTimeout=10" ;;
  *) FETCH_SSH="$FETCH_SSH -o BatchMode=yes -o ConnectTimeout=10" ;;
esac
if ! (
  [ -z "$FETCH_SSH" ] || export GIT_SSH_COMMAND="$FETCH_SSH"
  GIT_TERMINAL_PROMPT=0 GCM_INTERACTIVE=never GIT_ASKPASS= \
    git -c http.lowSpeedLimit=1000 -c http.lowSpeedTime=15 fetch origin >/dev/null 2>&1
); then
  fail 6 "Failed to fetch from origin. Check your network connection, your git credentials and the remote configuration." \
    "If this persists and looks like local repo corruption, try: git fetch --refetch origin"
fi

# Inspect before moving anything: down to the realignment below every step only
# reads, and a failed one leaves the branches alone. From here the template is
# ORIGIN_SHA, never origin/main again, because another fetch could move that.
ORIGIN_SHA="$(git rev-parse --verify 'refs/remotes/origin/main^{commit}' 2>/dev/null)" || ORIGIN_SHA=""
[ -n "$ORIGIN_SHA" ] || inspection_failed "git rev-parse origin/main"
OLD_MAIN="$(git rev-parse main 2>/dev/null)" || inspection_failed "git rev-parse main"

AHEAD="$(count_commits "$ORIGIN_SHA..main")" || inspection_failed "git rev-list --count origin/main..main"
if [ "$AHEAD" -gt 0 ]; then
  # An absent reflog is empty with status 0: no history to compare.
  ORIGIN_PAST="$(git reflog show --format='^%H' origin/main 2>/dev/null)" || inspection_failed "git reflog show origin/main"
  if [ -n "$ORIGIN_PAST" ]; then
    NOT_UPSTREAM="$(printf '%s\n' "$ORIGIN_PAST" | git rev-list -1 --stdin main 2>/dev/null)" || inspection_failed "git rev-list --stdin main"
    if [ -z "$NOT_UPSTREAM" ]; then
      fail 7 "The template's history on origin/main was rewritten, so /update has not moved any branch." \
        "Your own commits on local/main are untouched. Ask the template maintainer how to realign this clone, then re-run /update."
    fi
  fi
  ANC_RC=0
  git merge-base --is-ancestor main local/main 2>/dev/null || ANC_RC=$?
  [ "$ANC_RC" -le 1 ] || inspection_failed "git merge-base --is-ancestor main local/main"
  if [ "$ANC_RC" -eq 1 ]; then
    fail 7 "Local main has commits that are not on local/main, so /update has not moved any branch." \
      "To keep those commits, run these two commands, then re-run /update:" \
      "  git checkout local/main" \
      "  git merge --no-edit main"
  fi
  MB_RC=0
  MAIN_BASE="$(git merge-base main "$ORIGIN_SHA" 2>/dev/null)" || MB_RC=$?
  [ "$MB_RC" -le 1 ] || inspection_failed "git merge-base main origin/main"
  if [ -z "$MAIN_BASE" ]; then
    fail 1 "Unexpected failure: local main and origin/main share no history, so main cannot be realigned."
  fi
  OLD_MAIN="$MAIN_BASE"
fi

# From here OLD_MAIN is main's tip once any realignment is done.
BEHIND="$(count_commits "$OLD_MAIN..$ORIGIN_SHA")" || inspection_failed "git rev-list --count main..origin/main"
PENDING=false
ANC_RC=0
git merge-base --is-ancestor "$OLD_MAIN" local/main 2>/dev/null || ANC_RC=$?
[ "$ANC_RC" -le 1 ] || inspection_failed "git merge-base --is-ancestor main local/main"
[ "$ANC_RC" -eq 1 ] && PENDING=true
LIST_BASE="$OLD_MAIN"
if [ "$PENDING" = "true" ]; then
  MB_RC=0
  LIST_BASE="$(git merge-base "$OLD_MAIN" local/main 2>/dev/null)" || MB_RC=$?
  [ "$MB_RC" -le 1 ] || inspection_failed "git merge-base main local/main"
  [ -n "$LIST_BASE" ] || LIST_BASE="$OLD_MAIN"
fi
UP_TO_DATE=false
if [ "$BEHIND" -eq 0 ] && [ "$PENDING" != "true" ]; then UP_TO_DATE=true; fi

if [ "$AHEAD" -eq 0 ] && [ "$UP_TO_DATE" = "true" ]; then
  fail 9 "Already up to date. No template changes to pull."
fi

# Unattended, these wait until there is something to apply, so a quiet day
# stays quiet whatever state the vault is in.
if [ "$UNATTENDED" = "true" ]; then
  stop_if_dirty
  HEAD_BRANCH="$(git symbolic-ref --short -q HEAD 2>/dev/null || echo "")"
  if [ "$HEAD_BRANCH" != "local/main" ]; then
    fail 10 "Automatic update skipped — this vault is on '${HEAD_BRANCH:-a detached HEAD}', not local/main. Switch back and run /update when convenient."
  fi
fi

# Lift the model choices before the first branch move, so the checkout and
# rebase see the tracked persona files; finish_run puts them back on any exit.
if [ -f "$MODEL_CHOICES" ]; then
  CHOICES_RC=0
  CHOICES_OUT="$(bash "$MODEL_CHOICES" unapply 2>&1)" || CHOICES_RC=$?
  if [ "$CHOICES_RC" -eq 3 ]; then
    fail 5 "A persona file in .claude/agents/ has local edits besides your model choice, so /update cannot lift the choice for the rebase and no branch was moved." \
      "$CHOICES_OUT" \
      "Run these in order for each file named above. The cp saves a copy with your edit (use another name if that one is taken), or you can propose the edit to the template maintainer. Leave the cp out to discard the edit." \
      "  git update-index --no-skip-worktree <file>" \
      "  git --no-pager diff -- <file>" \
      "  cp <file> Workspace/Inbox/" \
      "  git checkout -- <file>" \
      "  bash $MODEL_CHOICES apply" \
      "Then re-run /update." \
      "Template maintainer only: to commit the edit instead of the cp, use git add -p -- <file>, leaving out the model: and effort: lines, then git commit."
  elif [ "$CHOICES_RC" -ne 0 ]; then
    fail 1 "Unexpected failure: model-choices.sh unapply exited $CHOICES_RC, so no branch was moved." \
      "$CHOICES_OUT" \
      "Re-run /update. If it fails again, run: bash $MODEL_CHOICES unapply"
  fi
fi

if [ "$AHEAD" -gt 0 ]; then
  # git branch -f refuses to move the checked-out branch.
  if [ "$(git symbolic-ref --short -q HEAD 2>/dev/null || echo "")" = "main" ]; then
    if ! git checkout local/main >/dev/null 2>&1; then
      fail 1 "Unexpected failure: could not check out local/main to realign main. No branch was moved."
    fi
    echo "Switched to local/main."
  fi
  if ! git branch -f main "$MAIN_BASE" >/dev/null 2>&1; then
    fail 1 "Unexpected failure: could not realign main with the template. Your commits are still on local/main." \
      "Re-run /update once no other git process is running."
  fi
  echo "Realigned main with the template; no commits were lost (they are on local/main)."
fi

if [ "$UP_TO_DATE" = "true" ]; then
  fail 9 "Already up to date. No template changes to pull."
fi

if [ "$PENDING" = "true" ]; then
  echo "Finishing an earlier update whose rebase was cancelled."
fi

if ! fast_forward_main; then
  fail 7 "Could not fast-forward main to origin/main. Nothing was rebased and local/main is unchanged." \
    "Re-run /update once no other git process is running. Inspect with: git log --oneline main..origin/main"
fi

# Unattended only: skip the checkout. The exit-10 guard above already
# proved HEAD is on local/main, and nothing between there and here moves
# HEAD — so the checkout is redundant, and worse, it acquires index.lock
# even when HEAD is already on the target branch (tested, git 2.54). With index.lock held by a
# concurrent process, that redundant acquisition is what previously made
# this run die here (fail 1) with main already fast-forwarded above and no
# rollback. Interactive mode keeps the checkout unchanged: a person may be
# on any branch, and this is what moves HEAD onto local/main for them.
if [ "$UNATTENDED" != "true" ]; then
  if ! git checkout local/main >/dev/null 2>&1; then
    startup_failed "git checkout local/main"
  fi
fi

if git rebase main >/dev/null 2>&1; then
  echo "**Template updated.** \`local/main\` rebased onto fresh \`main\`. Your personal commits replay on top."
  echo ""
  echo "**Incoming template changes:**"

  LOG_LINES="$(git log --oneline --no-decorate "$LIST_BASE"..main 2>/dev/null)"
  TOTAL="$(printf '%s\n' "$LOG_LINES" | grep -c .)"
  [ -z "$TOTAL" ] && TOTAL=0

  if [ "$TOTAL" -le 15 ]; then
    printf '%s\n' "$LOG_LINES" | while IFS= read -r line; do
      [ -n "$line" ] && printf -- '- %s\n' "$line"
    done
  else
    printf '%s\n' "$LOG_LINES" | head -15 | while IFS= read -r line; do
      [ -n "$line" ] && printf -- '- %s\n' "$line"
    done
    MORE=$((TOTAL - 15))
    echo "…and $MORE more — see CHANGELOG.md"
  fi

  # Name each kept choice whose template default this update changed (plan 242).
  if [ -f "$MODEL_CHOICES" ]; then
    NOTICES="$(bash "$MODEL_CHOICES" notices "$LIST_BASE" main 2>/dev/null)"
    [ -z "$NOTICES" ] || printf '\n%s\n' "$NOTICES"
  fi

  if [ -f "Vault/Scripts/migrate-notes-to-inbox.sh" ]; then
    bash Vault/Scripts/migrate-notes-to-inbox.sh --hook
  fi
  if [ -f "Vault/Scripts/migrate-to-workspace.sh" ]; then
    bash Vault/Scripts/migrate-to-workspace.sh --hook
  fi

  exit 0
elif [ "$UNATTENDED" = "true" ]; then
  if [ -d "$GITDIR/rebase-merge" ] || [ -d "$GITDIR/rebase-apply" ]; then
    # Capture the conflict list before aborting — the unmerged index is gone
    # once the rebase is cancelled.
    CONFLICTS="$(git diff --name-only --diff-filter=U 2>/dev/null)"
    if ! git rebase --abort >/dev/null 2>&1; then
      echo "RECOVERY FAILED: git rebase --abort did not complete — repo may be mid-rebase. Run /update to inspect."
    fi
    if ! git branch -f main "$OLD_MAIN" >/dev/null 2>&1; then
      echo "RECOVERY FAILED: could not reset main to $OLD_MAIN — run: git branch -f main $OLD_MAIN"
    fi
    echo "CONFLICTS (auto-cancelled — run /update to resolve interactively):"
    printf '%s\n' "$CONFLICTS"
  else
    if ! git branch -f main "$OLD_MAIN" >/dev/null 2>&1; then
      echo "RECOVERY FAILED: could not reset main to $OLD_MAIN — run: git branch -f main $OLD_MAIN"
    fi
    echo "Rebase could not start (another git process may be running). No rebase aborted; main rolled back. Run /update when the other operation finishes."
  fi
  exit 8
elif [ ! -d "$GITDIR/rebase-merge" ] && [ ! -d "$GITDIR/rebase-apply" ]; then
  startup_failed "git rebase main"
else
  echo "CONFLICTS:"
  git diff --name-only --diff-filter=U 2>/dev/null
  exit 8
fi
