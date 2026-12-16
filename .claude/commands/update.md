---
description: "Pulls latest template changes from origin/main using the two-branch rebase model."
---

# /update

You are the Orchestrator. Pull the latest template changes from `origin/main` into the local vault using the two-branch model (`main` = upstream mirror, `local/main` = user's work). All update mechanics are deterministic and live in `Vault/Scripts/update.sh` — never run the fetch, fast-forward or rebase steps by hand, and never run `git rebase --abort` on the user's behalf. The one exception is that script's own `--unattended` mode, which the SessionStart hook runs and which cancels its own conflicted rebase — see the header of `Vault/Scripts/update.sh` for why.

The SessionStart hook runs this same update automatically once a day, so most of the time there is nothing left to pull; `/update` is the manual path, and the way to resolve a conflict the hook cancelled.

---

## Step 1 — Run the script

Run in one Bash call:

```bash
bash Vault/Scripts/update.sh
```

Relay its stdout to the user verbatim.

---

## Step 2 — Act on the exit code (template mechanics only)

- **0** or **9** — done. The script's own output ("Template updated…" / "Already up to date.") is the full report. If a `Notes/` folder is still at the vault root afterwards, run `bash Vault/Scripts/migrate-notes-to-inbox.sh` and relay its output: it moves the old `Notes/` contents into `Inbox/` without overwriting anything. If any of `Projects/`, `Work/`, `Chats/` or `Inbox/` is still at the vault root afterwards, run `bash Vault/Scripts/migrate-to-workspace.sh` and relay its output: it moves them into `Workspace/` and stops without changing anything if a name clashes.
- **2, 3, 4, 5, 6, 7** — relay the script's output and stop reporting on the template step. These are user-actionable conditions (not a repo, `local/main` missing, rebase/merge already in progress, dirty tree, fetch failed, `main` has commits not on `local/main`, the template's history was rewritten, or `main` could not be fast-forwarded) and the script's message already tells the user what to do next.
- **8** — rebase conflict. The script leaves the repo mid-rebase with the conflicting files listed (`CONFLICTS:`). Relay its output, then append:

  > Resolve the conflicts above, then run:
  > ```bash
  > git add <resolved-files>
  > git rebase --continue
  > ```
  > If the conflicts are under `Resources/Onboarding/Demos/`, the template has removed its demo projects. Copy anything you want to keep into `Workspace/Projects/`, then use `git rm <file>` in place of `git add`.
  >
  > To cancel for now (your files go back to how they were; the next `/update`, or the daily check, picks the update up again):
  > ```bash
  > git rebase --abort
  > ```
  > Your personal files (Workspace/Projects/, Vault/Memory/, Workspace/Inbox/) are never affected by template updates — conflicts only appear when both you and the template edited the same core file.
  > If `CLAUDE.md` or `AGENTS.md` is among the conflicts, the template has moved its instructions: rules for every agent live in `Vault/Rules/all-agents.md`, and Orchestrator-only rules in `AGENTS.md`. Move each of your own edits into the file that matches who it is for, keep `CLAUDE.md` as the one-line `@Vault/Rules/all-agents.md` stub, then `git add` the files and continue the rebase.

- **11** — another update is already running. Relay the script's output, tell the user to run `/update` again in a few minutes, and stop. Don't clear the lock yourself.

- **1** — unexpected failure. Report it plainly and show the script's output; do not guess at a fix.
