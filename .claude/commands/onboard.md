---
description: "Runs first-time workspace setup: pull-only repo lock, .env and local memory, Caveman, recommended plugins, onboarding guide."
---

# /onboard

You are the Orchestrator. Run first-time workspace setup. Execute all steps in order. Narrate each step briefly as you go.

> **Note:** This command also runs automatically via the SessionStart hook (`.claude/hooks/session-start-onboarding.sh`) when `Vault/Memory/onboarding-flags.json` lacks the required flag-set. Run it manually for re-runs, debugging, or to install plugins that previously failed. After successful steps, write per-step flags to `Vault/Memory/onboarding-flags.json` (see hook script for canonical key list).
>
> **Recovery — corrupted `onboarding-flags.json`:** if a flag write was interrupted (Claude crash mid-write) and the file becomes malformed, the hook treats it as "flag absent" and re-runs the full onboarding flow on next session. Tier 1 ops are idempotent. Tier 2 plugin installs are idempotent (Claude Code reports "already installed"). No manual repair needed — fix or delete the malformed JSON and re-open the chat.

---

## Step 1 — Lock repo to read-only (pull only)

Run the following commands to prevent accidental pushes back to the template repo and set up a personal local branch:

```bash
git remote set-url --push origin no_push
git config core.hooksPath .githooks
chmod +x .githooks/pre-commit .githooks/pre-push 2>/dev/null || true
git checkout -b local/main 2>/dev/null || git checkout local/main
```

- First command disables push — `git push` will fail with a clear error.
- Second command activates both git hooks (commit and push gates) as a backup layer.
- Third command makes both hooks executable. Drive for desktop drops the exec bit; this restores it (a no-op on Windows).
- Fourth command creates and switches to `local/main` — all personal commits go here; `main` stays clean as the upstream mirror. If the branch already exists (re-run), it just checks it out.

Report: "Repo locked to pull-only, switched to local/main ✓"

If not a git repo (no `.git/` folder), skip silently.

---

## Step 2 — Link extra folders into `Workspace/` (optional)

Ask once: "Link any extra folders into `Workspace/`? For example, your team's shared projects folder. (y/n)"

- **No:** report "No folders linked. Run `/link-folder` any time to add one." and go on to Step 3.
- **Yes:** read `.claude/skills/link-folder/SKILL.md` and follow its § add (the skill is user-invoked only, so read it rather than calling it). The person types the folder path; never search for it. After each link, ask "Link another? (y/n)" and repeat until they say no.

A Google Drive shared folder on a Mac usually looks like `~/Library/CloudStorage/GoogleDrive-<your-email>/Shared drives/Team/Shared Projects`. Show this as an example only. Never fill in or store the person's email address.

Links are per-clone and git-ignored. If your editor misbehaves after linking, run `/link-folder remove <name>`.

---

## Step 3 — Undo an old settings edit

`.vscode/settings.json` is tracked by git, and onboarding leaves it alone: a local edit there blocks `/update` and the daily automatic update.

If `git diff -- .vscode/settings.json` shows only a `"git.enabled"` line, undo it with:
`git checkout -- .vscode/settings.json`

Otherwise there is nothing to do in this step.

---

## Step 4 — Create .env, seed local memory, and seed the personal scratchpad

Check if `.env` exists in the vault root.

- **If it does not exist:** Copy `.env.example` to `.env`. Leave all values as-is — do not fill in or prompt for any keys. Report: "`.env` created from `.env.example`. Fill in your API keys before first use. Never commit this file."
- **If it already exists:** Report: "`.env` already present — skipped."

Then check if `Vault/Memory/context.md` exists (idempotent, same shape as `install.sh`/`install.bat`'s own copy-if-absent step).

- **If it does not exist:** Copy `Vault/Memory/context.example.md` to `Vault/Memory/context.md` — `cp` only, never overwrite an existing file. Report: "`Vault/Memory/context.md` created from template — your local team memory."
- **If it already exists:** Report: "`Vault/Memory/context.md` already present — skipped." This is the common case when the installer already ran.

Then check if `Workspace/Inbox/Notes.md` exists (same copy-if-absent shape again).

- **If it already exists:** Report: "`Workspace/Inbox/Notes.md` already present — skipped." This is the common case when the installer already ran. If any of the legacy paths below is a regular file, leave both files untouched and tell the user the legacy file remains. Do not run either migration or seed a replacement.
- **Otherwise, if any legacy scratchpad exists:** Before running either migration, check whether any of `Inbox/Notes.md`, `Inbox/Personal/Notes.md`, `Inbox/Team/Notes.md` or `Notes/Personal/Notes.md` is a regular file. If so, run `bash Vault/Scripts/migrate-notes-to-inbox.sh` only when a `Notes/` directory exists at the vault root, then run `bash Vault/Scripts/migrate-to-workspace.sh`. Relay each reported outcome as it appears, including skips and failures. Do not seed a scratchpad on this run, even if either migration skips or fails. Do not retry or recheck for the purpose of seeding.
- **Otherwise:** Copy `Resources/Onboarding/Notes.example.md` to `Workspace/Inbox/Notes.md` — `cp` only, never overwrite an existing file. Report: "`Workspace/Inbox/Notes.md` created from template — your personal scratchpad, git-ignored and yours to edit freely."

---

## Step 5 — Create .mcp.json (optional)

Check if `.mcp.json` exists in the vault root. This step is **optional** — unlike `.env`, no copy is required for the template to work.

- **If it does not exist and the user wants project MCP servers:** Copy `.mcp.json.example` to `.mcp.json` and add server definitions there. Report: "`.mcp.json` created from `.mcp.json.example`. Add your MCP server definitions before use."
- **Otherwise:** Skip. Report: "`.mcp.json` skipped — optional, add later if project MCP servers are needed."

---

## Step 6 — Check the Senior Adviser setup

Confirm `Resources/SOPs/Advisor Checkpoints SOP.md` exists.

- **Found:** Report: "Advisor Checkpoints SOP ✓"
- **Missing:** Warn the user: "⚠️ `Resources/SOPs/Advisor Checkpoints SOP.md` is missing. @{SeniorAdviser} checkpoints will not work until this file is restored from the template."

@{SeniorAdviser} runs on Claude Fable 5.2 by default. Ask once: "Do you have Fable access (Claude Fable 5.2)? (yes / no / unsure)"

- **No:** run `bash Vault/Scripts/model-choices.sh set SeniorAdviser claude-opus-5-6 xhigh` and relay its output. Report: "@{SeniorAdviser} set to Claude Opus 5.6 at xhigh effort for this copy of the vault."
- **Yes or unsure:** change nothing. Report: "@{SeniorAdviser} stays on the template default."

Once the answer has been acted on, set `tier2_model_choice` to `true` in `Vault/Memory/onboarding-flags.json` (read-modify-write, preserve other keys), so the question is asked once. If the user won't answer, write `"skipped"` instead. If the script exits non-zero, relay its output as a one-line warning, leave the flag unset and go on to Step 7.

Then tell the user: "You can change any persona's model later with `bash Vault/Scripts/model-choices.sh set <RoleToken> <model> <effort>`, or go back to the template's choice with `bash Vault/Scripts/model-choices.sh set <RoleToken> default`. Your choice stays in this copy of the vault and survives `/update`."

---

## Step 7 — Install Caveman + activate lite

First, check if Node.js is available:

```bash
node --version
```

**If Node.js not found:** on Windows, install it via `winget` (below) and retry. On macOS and Linux, do not install anything — give the user the instruction below and skip Caveman.

**Windows:**
```powershell
winget install -e --id OpenJS.NodeJS.LTS --silent
```

**macOS:** do **not** auto-install. Tell the user:

> ⚠️ Caveman needs Node.js, which is not installed. Install it yourself with either:
>   - Homebrew (if you have it): `brew install node`
>   - Or the official installer: https://nodejs.org/en/download
>
> Then re-run `/onboard`. Everything else is already set up — Caveman is an optional token-saving plugin, not a requirement.

Write `tier1_node` and `tier2_caveman` as `"skipped"` (never `true`) in `Vault/Memory/onboarding-flags.json`, then skip to Step 8. Do not install Homebrew on the user's behalf: it is a system-wide change that is theirs to make.

**Linux:** do **not** auto-install. Tell the user:

> ⚠️ Caveman needs Node.js, which is not installed. Install it with your distribution's package manager — for example `sudo apt-get install nodejs npm` on Debian or Ubuntu — then re-run `/onboard`. Caveman is an optional token-saving plugin, not a requirement.

Write `tier1_node` and `tier2_caveman` as `"skipped"` (never `true`) in `Vault/Memory/onboarding-flags.json`, then skip to Step 8. Do not run `sudo` on the user's behalf.

After a Windows install, refresh PATH and retry `node --version`. If that install fails too, write `tier1_node` and `tier2_caveman` as `"skipped"` (never `true`) in `Vault/Memory/onboarding-flags.json` and print:

> ⚠️ Caveman skipped — could not install Node.js automatically. Install Node.js LTS manually then re-run `/onboard`.

**Once Node.js is confirmed**, confirm the Caveman plugin is installed (its hooks run via Node at session start). The vault's `.claude/settings.json` already declares the caveman marketplace and enables `caveman@caveman`, so Claude Code installs it at the trust prompt. `autoUpdate` is explicitly `false` (see the accepted-risk note in `Resources/Onboarding/SETUP.md`), so the user runs `/plugin marketplace update` manually to get the latest.

**If it isn't installed**, don't install it yourself: as with Step 8, you can't run `/plugin`. Print these commands for the user to run:

```
/plugin marketplace add JuliusBrussee/caveman
/plugin install caveman@caveman
```

Then write `{"snoozed_until":"YYYY-MM-DD"}` (30 days on) for `tier2_caveman` in `Vault/Memory/onboarding-flags.json` and move on to Step 8. The session-start hook reminds the user after that date.

**Once it's installed**, activate lite mode by invoking `/caveman lite`, set `tier2_caveman` to `true`, and report: "Caveman installed (plugin) and set to lite mode."

---

## Step 8 — Install recommended plugins

The full recommended plugin roster is declared in `.claude/settings.json` (`extraKnownMarketplaces` + `enabledPlugins`) and auto-installs on first launch after the trust prompt. For whichever plugin failed to auto-install (check `/plugin`), print its commands below for the user to run.

**This step is the user's to run.** You can't run `/plugin`, and you never install a plugin through Bash, whatever the permission mode. Print the exact `/plugin` commands for any plugin that is missing and let the user run them.

**Plugin flag values.** A `tier2_plugin_*` key in `Vault/Memory/onboarding-flags.json` is read from Claude Code's install state, so never write `true` to one. You only ever write one of two values:
- `"skipped"`: the user doesn't want this plugin. Permanent; onboarding stops asking.
- `{"snoozed_until":"YYYY-MM-DD"}`: the commands have been shown, so ask again after that date (30 days on). Use this for a failed install too.

The same two values work on every `tier2_*` key. An installed plugin always counts as done, whatever its flag says.

**context-mode** (context-window management):
```
/plugin marketplace add mksglu/context-mode
/plugin install context-mode@context-mode
```

**document-skills**:
```
/plugin marketplace add anthropics/skills
/plugin install document-skills@anthropic-agent-skills
```

**skill-creator** (create and improve skills):
```
/plugin marketplace add anthropics/claude-plugins-official
/plugin install skill-creator@claude-plugins-official
```

**frontend-design** (production UI generation):
```
/plugin marketplace add anthropics/claude-plugins-official
/plugin install frontend-design@claude-plugins-official
```

Report: "All plugins declared in `.claude/settings.json` `enabledPlugins` installed ✓ — restart Claude Code to activate."

If any plugin command fails, print a warning for that plugin and continue with the rest:

> ⚠️ [plugin-name] skipped — install manually: `/plugin marketplace add [source]` then `/plugin install [plugin-name]`

### Optional plugins (install yourself)

These aren't in `.claude/settings.json`, so nothing installs them and onboarding never asks about them. Install one yourself if you want it; once it's installed, onboarding ignores it.

Clones that used higgsfield before 30/09/2026: run `/plugin install higgsfield@higgsfield` to keep it. If that fails with the error in the known-issue note below, the workaround there still applies.

**higgsfield** (Higgsfield AI generation skills — image/video/audio for the AI-Cinema unit):
```
/plugin marketplace add higgsfield-ai/skills
/plugin install higgsfield@higgsfield
```

> **Known issue (recorded 14/07/2026, CLI 2.1.208 — delete this block once a CLI release parses the marketplace `skills` field):** the higgsfield install can fail with *"This plugin uses a source type your Claude Code version does not support. Update Claude Code and try again."* The message is misleading — updating does not fix it. The upstream marketplace.json carries a `skills: [{name, path, invoke}]` field that current CLIs cannot parse. **Only apply the workaround below if you hit this exact error** — a fixed CLI or upstream needs no intervention. The strip step is a safe no-op when the `skills` field is absent.
>
> 1. Back up and strip the field from the local marketplace cache:
>    ```bash
>    cd ~/.claude/plugins/marketplaces/higgsfield/.claude-plugin
>    cp marketplace.json marketplace.json.bak
>    python3 -c "import json; m=json.load(open('marketplace.json')); m['plugins'][0].pop('skills', None); json.dump(m, open('marketplace.json','w'), indent=2)"
>    ```
> 2. Retry: `/plugin install higgsfield@higgsfield` — now succeeds.
> 3. Restore the original: `mv marketplace.json.bak marketplace.json`
>
> Caveat: `/higgsfield:*` skill commands may not register until the CLI supports the `skills` field — the plugin files are cached either way, and the Higgsfield MCP connector tools work regardless. Running `claude plugin marketplace update higgsfield` then reinstalling hits the same error until then; the same workaround applies.

---


## Step 9 — Setup complete

Read the team roster from `Vault/Memory/theme-name-map.md` (the role → name map and file-path table) and print it. Root `AGENTS.md` carries no roster table — its `## Theme & Roster` section only points to the name map.

Then print:

> **Workspace ready.**
> Drop GitHub repo URLs into `Resources/Git/IMPORT.local.md` and run `/import-repos` to set up your reference library.
> Drop documentation URLs into `Resources/Refs/IMPORT.local.md` and run `/import-ref` to index reference docs.
> (Maintainers use `IMPORT.md` in the same folders.)
> Send any message to begin — the Orchestrator will route it.

---

## Step 10 — Open the onboarding guide

Open `Resources/Learn/index.html` in the default browser:

**Windows:**
```powershell
if (-not $env:CLAUDE_PROJECT_DIR) {
  Write-Host "⚠️ CLAUDE_PROJECT_DIR unset. Run from inside Claude Code, or open Resources/Learn/index.html manually."
} else {
  Start-Process "$env:CLAUDE_PROJECT_DIR/Resources/Learn/index.html"
}
```

**macOS / Linux:**
```bash
if [ -z "${CLAUDE_PROJECT_DIR}" ]; then
  echo "⚠️ CLAUDE_PROJECT_DIR unset. Run from inside Claude Code, or open Resources/Learn/index.html in your browser manually."
elif command -v xdg-open >/dev/null 2>&1; then
  xdg-open "${CLAUDE_PROJECT_DIR}/Resources/Learn/index.html"   # Linux desktops
else
  open "${CLAUDE_PROJECT_DIR}/Resources/Learn/index.html"       # macOS (on Linux, open is util-linux's console tool, not a browser opener)
fi
```

Tell the user:

> **Your onboarding guide is now open in the browser.**
> It's a single scrolling page — Team, How it works, Who it's for, and a collapsed Reference section (commands, FAQ). Bookmark it — you can come back any time, or ask the Orchestrator to open it again.
