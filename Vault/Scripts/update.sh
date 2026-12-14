#!/usr/bin/env bash
# Exit codes:
#   0 success (rebase clean)      5 dirty working tree
#   1 unexpected failure          6 fetch failed
#   2 not a git repository        7 main could not be updated safely
#   3 local/main (or main) missing 8 rebase conflict (left mid-rebase)
#   4 rebase/merge already in progress
#   9 already up to date
#  10 not on local/main (unattended mode only)

set -u

UNATTENDED=false
[ "${1:-}" = "--unattended" ] && UNATTENDED=true

STATE_FILE="Vault/Memory/.update-check-state"

fail() {
  code="$1"
  shift
  for line in "$@"; do
    printf '%s\n' "$line"
  done
  exit "$code"
}

TOPLEVEL="$(git rev-parse --show-toplevel 2>/dev/null)"
if [ -z "$TOPLEVEL" ]; then
  fail 2 "Not a git repository — /update cannot run."
fi
cd "$TOPLEVEL" || fail 1 "Could not cd to repo root: $TOPLEVEL"
# Drive for desktop drops the git hooks' exec bit; restore it on every run (plan 154).
chmod +x .githooks/pre-commit .githooks/pre-push 2>/dev/null || true

GITDIR="$(git rev-parse --git-dir 2>/dev/null)"
if [ -z "$GITDIR" ]; then
  fail 1 "Could not resolve .git directory."
fi
if [ -d "$GITDIR/rebase-merge" ] || [ -d "$GITDIR/rebase-apply" ] || [ -f "$GITDIR/MERGE_HEAD" ]; then
  fail 4 "A rebase or merge is already in progress. Resolve it (git rebase --continue / --abort, or git merge --continue / --abort) before re-running /update."
fi

if ! git rev-parse --verify local/main >/dev/null 2>&1 || ! git rev-parse --verify main >/dev/null 2>&1; then
  fail 3 "local/main branch not found. Run /onboard first to set up the two-branch model, then re-run /update."
fi

if [ "$UNATTENDED" = "true" ]; then
  HEAD_BRANCH="$(git symbolic-ref --short -q HEAD 2>/dev/null || echo "")"
  if [ "$HEAD_BRANCH" != "local/main" ]; then
    fail 10 "Automatic update skipped — this vault is on '${HEAD_BRANCH:-a detached HEAD}', not local/main. Switch back and run /update when convenient."
  fi
fi

if [ -f "Vault/Scripts/git-dfs-guard.sh" ]; then
  DFS_OUT="$(bash Vault/Scripts/git-dfs-guard.sh 2>&1)"
  printf '%s\n' "$DFS_OUT"
fi

DIRTY="$(git status --porcelain 2>/dev/null)"
if [ -n "$DIRTY" ]; then
  echo "You have uncommitted changes. Commit or stash them before updating, then re-run /update."
  echo ""
  echo "$DIRTY" | head -20
  echo ""
  case "$DIRTY" in
    *".vscode/settings.json"*)
      echo "Note: .vscode/settings.json was edited by an older onboarding step (retired by plan 185). If 'git diff -- .vscode/settings.json' shows only a \"git.enabled\" line, clear it with: git checkout -- .vscode/settings.json"
      ;;
  esac
  echo "Note: if a file shows as modified here but 'git diff -- <file>' is empty, it is a Google Drive sync phantom — clear it with: git checkout -- <file>"
  exit 5
fi

# Bounded-hang fetch — same speed floor the SessionStart hook uses, so an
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

mkdir -p "Vault/Memory" 2>/dev/null || true
ORIGIN_SHA="$(git rev-parse origin/main 2>/dev/null || echo "")"
NOW_EPOCH="$(date +%s 2>/dev/null || echo 0)"
{
  printf 'last_check=%s\n' "$NOW_EPOCH"
  printf 'last_seen_origin=%s\n' "$ORIGIN_SHA"
} > "$STATE_FILE" 2>/dev/null || true

AHEAD="$(git rev-list --count origin/main..main 2>/dev/null)"
[ -z "$AHEAD" ] && AHEAD=0
if [ "$AHEAD" -gt 0 ]; then
  ORIGIN_PAST="$(git reflog show --format='^%H' origin/main 2>/dev/null)"
  if [ -n "$ORIGIN_PAST" ]; then
    if NOT_UPSTREAM="$(printf '%s\n' "$ORIGIN_PAST" | git rev-list -1 --stdin main 2>/dev/null)" && [ -z "$NOT_UPSTREAM" ]; then
      fail 7 "The template's history on origin/main was rewritten, so /update has not moved any branch." \
        "Your own commits on local/main are untouched. Ask the template maintainer how to realign this clone, then re-run /update."
    fi
  fi
  if ! git merge-base --is-ancestor main local/main 2>/dev/null; then
    fail 7 "Local main has commits that are not on local/main, so /update has not moved any branch." \
      "To keep those commits, run these two commands, then re-run /update:" \
      "  git checkout local/main" \
      "  git merge --no-edit main"
  fi
  MAIN_BASE="$(git merge-base main origin/main 2>/dev/null)"
  if [ -z "$MAIN_BASE" ]; then
    fail 1 "Unexpected failure: local main and origin/main share no history, so main cannot be realigned."
  fi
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

BEHIND="$(git rev-list --count main..origin/main 2>/dev/null)"
[ -z "$BEHIND" ] && BEHIND=0
PENDING=false
ANC_RC=0
git merge-base --is-ancestor main local/main 2>/dev/null || ANC_RC=$?
[ "$ANC_RC" -eq 1 ] && PENDING=true
if [ "$BEHIND" -eq 0 ] && [ "$PENDING" != "true" ]; then
  fail 9 "Already up to date. No template changes to pull."
fi

OLD_MAIN="$(git rev-parse main 2>/dev/null)"
LIST_BASE="$OLD_MAIN"
if [ "$PENDING" = "true" ]; then
  LIST_BASE="$(git merge-base main local/main 2>/dev/null)"
  [ -n "$LIST_BASE" ] || LIST_BASE="$OLD_MAIN"
  echo "Finishing an earlier update whose rebase was cancelled."
fi

CURRENT_BRANCH="$(git symbolic-ref --short -q HEAD 2>/dev/null || echo "")"
if [ "$CURRENT_BRANCH" = "main" ]; then
  if ! git merge --ff-only origin/main >/dev/null 2>&1; then
    fail 7 "Could not fast-forward main to origin/main. Nothing was rebased and local/main is unchanged." \
      "Re-run /update once no other git process is running. Inspect with: git log --oneline main..origin/main"
  fi
else
  if ! git fetch . origin/main:main >/dev/null 2>&1; then
    fail 7 "Could not fast-forward main to origin/main. Nothing was rebased and local/main is unchanged." \
      "Re-run /update once no other git process is running. Inspect with: git log --oneline main..origin/main"
  fi
fi

# Unattended only: skip the checkout. The exit-10 guard near the top already
# proved HEAD is on local/main, and nothing between there and here moves
# HEAD — so the checkout is redundant, and worse, it acquires index.lock
# even when HEAD is already on the target branch (tested, git 2.54). With index.lock held by a
# concurrent process, that redundant acquisition is what previously made
# this run die here (fail 1) with main already fast-forwarded above and no
# rollback. Interactive mode keeps the checkout unchanged: a person may be
# on any branch, and this is what moves HEAD onto local/main for them.
if [ "$UNATTENDED" != "true" ]; then
  if ! git checkout local/main >/dev/null 2>&1; then
    fail 1 "Unexpected failure: could not check out local/main."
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
else
  echo "CONFLICTS:"
  git diff --name-only --diff-filter=U 2>/dev/null
  exit 8
fi
