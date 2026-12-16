#!/usr/bin/env bash

set -e

cd "$(dirname "$0")"
if [ ! -f AGENTS.md ] || [ ! -d .githooks ] || [ ! -e .git ]; then
  echo "✗ This doesn't look like the vault folder: $(pwd)"
  exit 1
fi

echo "=== Vault install ==="

if [ "${CLAUDE_TEMPLATE_MAINTAINER:-}" = "1" ]; then
  echo "  Maintainer mode detected (CLAUDE_TEMPLATE_MAINTAINER=1)"
  echo "  Push will remain enabled."
else
  if git remote get-url origin >/dev/null 2>&1; then
    git remote set-url --push origin no_push
    echo "✓ Push to upstream blocked (fetch-only)"
  else
    echo "  (no 'origin' remote — skipping push-block)"
  fi
fi

git config core.hooksPath .githooks
RESOLVED_HOOKS=$(git config --get core.hooksPath)
if [ "$RESOLVED_HOOKS" = ".githooks" ]; then
  echo "✓ Git hooks activated (core.hooksPath=$RESOLVED_HOOKS)"
else
  echo "✗ Git hooks NOT activated — got: '$RESOLVED_HOOKS' (expected '.githooks')"
  exit 1
fi

chmod +x .githooks/pre-commit .githooks/pre-push 2>/dev/null || true
chmod +x .claude/hooks/*.sh 2>/dev/null || true
chmod +x Vault/Scripts/*.sh 2>/dev/null || true
chmod +x .claude/statusline.sh 2>/dev/null || true

git config core.fileMode false
echo "✓ core.fileMode=false (exec-bit diff noise suppressed)"
find .claude/skills -name '*.sh' -exec chmod +x {} + 2>/dev/null || true

if [ -f .env ]; then
  echo "  .env already exists, skipping"
elif [ -e .env ] || [ -L .env ]; then
  echo "⚠ .env not created — .env exists but is not a regular file (broken link or folder?). Fix or remove it, then re-run install.sh"
elif [ ! -e .env ] && [ ! -L .env ] && [ -s .env.example ] && (umask 077 && cp .env.example .env); then
  echo "✓ .env created — open it and add your credentials"
else
  echo "⚠ .env not created — .env.example is missing, empty or unreadable (partial pull?). Pull again, then re-run install.sh"
fi

if [ -f Vault/Memory/context.md ]; then
  echo "  Vault/Memory/context.md already exists, skipping"
elif [ -s Vault/Memory/context.example.md ] && cp Vault/Memory/context.example.md Vault/Memory/context.md; then
  echo "✓ Vault/Memory/context.md created from template — your local team memory"
else
  echo "⚠ Vault/Memory/context.md not created — context.example.md is missing, empty or unreadable (partial pull?). Pull again, then re-run install.sh"
fi

# Seed Workspace/Inbox/Notes.md, unless an old-layout Notes.md is still waiting
# to be moved there (seeding would make the migration stop on a clash).
OLD_NOTES=""
for f in Inbox/Notes.md Inbox/Personal/Notes.md Inbox/Team/Notes.md Notes/Personal/Notes.md; do
  [ -f "$f" ] && { OLD_NOTES="$f"; break; }
done
MOVE_CMD="bash Vault/Scripts/migrate-to-workspace.sh"
[ -f Notes/Personal/Notes.md ] && MOVE_CMD="bash Vault/Scripts/migrate-notes-to-inbox.sh && $MOVE_CMD"
if [ -f Workspace/Inbox/Notes.md ]; then
  echo "  Workspace/Inbox/Notes.md already exists, skipping"
elif [ -n "$OLD_NOTES" ]; then
  echo "  Workspace/Inbox/Notes.md not seeded — your $OLD_NOTES moves there at your next Claude Code session, or run: $MOVE_CMD"
elif [ -s Resources/Onboarding/Notes.example.md ] && mkdir -p Workspace/Inbox && cp Resources/Onboarding/Notes.example.md Workspace/Inbox/Notes.md; then
  echo "✓ Workspace/Inbox/Notes.md created from template — your personal scratchpad"
else
  echo "⚠ Workspace/Inbox/Notes.md not created — Notes.example.md is missing, empty or unreadable (partial pull?). Pull again, then re-run install.sh"
fi

echo ""
if [ "${CLAUDE_TEMPLATE_MAINTAINER:-}" = "1" ]; then
  echo "Maintainer install complete."
  echo "  - pre-commit + pre-push hooks honour CLAUDE_TEMPLATE_MAINTAINER=1 → your commits and pushes work normally."
  echo "  - Set CLAUDE_TEMPLATE_MAINTAINER=1 in your shell profile (e.g. ~/.bashrc, ~/.zshrc) so it persists."
else
  echo "Teammate install complete."
  echo "  - You can edit Workspace/ freely — it's gitignored."
  echo "  - Commits touching other paths are blocked by .githooks/pre-commit."
  echo "  - Pushes are blocked (push URL set to 'no_push' + pre-push hook)."
  echo "  - Template updates arrive automatically (at most once a day, at session start). Run /update in Claude Code to pull now."
fi
echo ""
echo "Next steps:"
echo "  1. Open Claude Code in this folder. SessionStart hook runs /onboard automatically."
echo "  2. If onboarding flow didn't appear, run /onboard manually."
echo "  3. New users: read Resources/Onboarding/team-onboarding-guide.md"
echo "  4. Maintainers/ops: see Resources/Onboarding/SETUP.md"
