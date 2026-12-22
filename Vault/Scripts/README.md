# Vault Scripts

The shell scripts that check, update and migrate this vault. Commands, hooks and the maintainer call them; none needs to be run by hand day to day except `validate.sh` when you change the template. Run every script from the repository root. Validator Check 30 keeps the tables below in step with the folder.

## Scripts

| Script | What it does | Run by |
|---|---|---|
| `validate.sh` | Read-only consistency checker for the template: roster, tokens, links, counts, hooks, regression tests and more, one numbered check each. | The maintainer by hand before committing; the git pre-commit hook `.githooks/pre-commit`, only when `CLAUDE_TEMPLATE_MAINTAINER=1`, and then as a warning that never blocks. |
| `update.sh` | Pulls template changes from `origin/main` into `local/main` by rebase, under a lock, and reports the result as a numbered exit code. | `/update`; the SessionStart hook `.claude/hooks/update-check.sh` with `--unattended`, once a day at most. |
| `model-choices.sh` | Applies this clone's own model and effort choices from `Vault/Config/model-choices.local.md` (git-ignored) to persona files, marks those files skip-worktree, and removes the choices again; also `set` and `status`. | `update.sh` (removes the choices before it moves branches, re-applies them on every exit except one that leaves a rebase open, when `apply` waits); the SessionStart hook `.claude/hooks/update-check.sh`, every session; `/onboard` and `/update`; by hand with `set <RoleToken> <model> <effort>` or `set <RoleToken> default`. |
| `git-dfs-guard.sh` | Removes the " N" duplicates that Google Drive and similar sync tools create, in `.git/refs` (where they break `git fetch`) and in the working tree; a duplicate that differs from its original is kept and reported. | `update.sh`; `.claude/hooks/update-check.sh`, only when `update.sh` is absent. |
| `link-folder.sh` | Adds, lists and removes links in `Workspace/` to folders outside the vault (symlinks on macOS and Linux, junctions on Windows). | The `/link-folder` skill. |
| `migrate-notes-to-inbox.sh` | One-off move of an old root `Notes/` folder into `Inbox/`; never overwrites, and refuses when either folder is a link. | `.claude/hooks/session-start-onboarding.sh` with `--hook`; `update.sh` with `--hook`; `/update` and `/onboard` when the old folder is still there. `install.sh` and `install.bat` print the command for the user. |
| `migrate-to-workspace.sh` | One-off move of the old root `Projects/`, `Work/`, `Chats/` and `Inbox/` folders into `Workspace/`; stops untouched on any name clash. | Same callers as `migrate-notes-to-inbox.sh`. |
| `sync-theme.sh` | Rewrites each persona file's H1 name from `Vault/Memory/theme-name-map.md`. | By hand, as a step in the [Theme SOP](../../Resources/SOPs/Theme%20SOP.md) verification checklist. |

## Shared files in `lib/`

| File | What it does | Used by |
|---|---|---|
| `map-parse.sh` | Functions that read the YAML block of `Vault/Memory/theme-name-map.md`. | Sourced by `validate.sh` and `sync-theme.sh`. |
| `context-size.sh` | Prints the injected size of a file in bytes, HTML comments stripped. | `validate.sh` Check 15; `/memory-reconcile`. |
| `portability-bans.tsv` | The list of shell patterns that do not work on every supported platform: file glob, pattern, reason. | `validate.sh` Check 29. |

## Regression tests in `tests/`

Validator Check 26 runs every `tests/*.sh` from the repository root, one at a time with a time limit; on macOS it uses the stock `/bin/bash` so the scripts keep working on bash 3.2. To run one by hand, from the repository root: `bash Vault/Scripts/tests/<name>.sh`. Exit 0 is a pass, 1 a failure and 2 a missing prerequisite (Check 26 reports that as a warning). Most tests build throwaway repositories in a temp folder and never touch this one.

| Test | What it guards |
|---|---|
| `brainstorm-session-regression.sh` | The brainstorming skill's `stop-server.sh` deletes only its own temporary session folder. |
| `capture-policy-regression.sh` | The capture hook's redaction of the browser companion's session key, and the permission and Stop rules in `.claude/settings.json`. |
| `delivery-contract-regression.sh` | The session queue template's pick and delete rules, and the closure rules in the Sub-Agent Architecture SOP § Tracking work through delivery. |
| `git-dfs-guard-regression.sh` | `git-dfs-guard.sh` removes only identical twins. |
| `import-contract-regression.sh` | The credential preflight in `/import-ref` and `/import-repos`. |
| `index-parity-regression.sh` | Validator Check 30: the indexes in `Resources/Research/` and here list every file. |
| `install-bat-regression.sh` | `install.bat` checks each step before it reports success. |
| `link-check-regression.sh` | Validator Check 6: internal markdown links resolve. |
| `link-folder-regression.sh` | `link-folder.sh` add, list and remove, and its safety refusals. |
| `load-orchestrator-rules-regression.sh` | The `.claude/hooks/load-orchestrator-rules.sh` hook. |
| `migrate-workspace-regression.sh` | `migrate-to-workspace.sh` moves and clash handling. |
| `model-choices-regression.sh` | `model-choices.sh`: a bad line changes nothing, apply and unapply leave `git status` clean, unknown tokens, a missing choices file, unapply refusing over other local edits, apply on a conflicted file. |
| `onboarding-contract-regression.sh` | The structure of `/onboard`, including its legacy scratchpad migration step. |
| `onboarding-regression.sh` | The onboarding and plugin-version SessionStart hooks, and validator Checks 14 and 25. |
| `persona-contract-regression.sh` | Who-decides-what wording in skill, persona and command files, and validator Check 5's ban on web tools. |
| `pre-commit-regression.sh` | `.githooks/pre-commit` allows new `Workspace/` files and blocks everything else. |
| `read-guard-regression.sh` | The `.claude/hooks/read-guard.sh` hook. |
| `redact-regression.sh` | Key redaction in `.claude/hooks/capture-log.sh`. |
| `soft-limit-regression.sh` | The three 200k soft-limit hooks. |
| `subagent-guard-regression.sh` | The `.claude/hooks/subagent-session-guard.sh` hook. |
| `transcript-extractor-regression.sh` | The review-claudemd skill's transcript extractor. |
| `update-check-regression.sh` | `.claude/hooks/update-check.sh` retry window and state file. |
| `update-transaction-regression.sh` | What each `update.sh` exit path leaves behind. |
