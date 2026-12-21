# First-Run Setup

Everything needed to deploy a new instance of this vault from scratch.

> **Auto-onboarding is on.** The first time you open this folder in Claude Code, a SessionStart hook detects missing setup and runs onboarding automatically — silent where possible, narrated only for slash-command installs (plugins, Caveman). If you've already onboarded (signals: git hooks active, `.env` present, plugins installed), the hook back-fills flags silently and you'll see nothing.
>
> If you prefer the manual flow, follow the steps below — they still work, and explain what the hook does under the hood. Maintainers should `export CLAUDE_TEMPLATE_MAINTAINER=1` to suppress the hook entirely. Set it in your shell profile only and never save it as a permission allow rule: a saved `CLAUDE_TEMPLATE_MAINTAINER=1 git commit *` or `CLAUDE_TEMPLATE_MAINTAINER=1 git push *` rule bypasses the pre-commit and pre-push guards for every later command.

---

## Prerequisites

Before you start, make sure these are on your machine:

- **A POSIX shell and `bash`.** On Windows this means Git Bash, which ships with Git for Windows. The vault's hooks are bash scripts, and `.claude/settings.json` invokes them through a shell expression that needs a POSIX shell to evaluate before it needs `bash` itself.
- **`jq`.** Required by the vault's hooks and the validator, including the hook that runs first-time setup. Without it, auto-onboarding is skipped and `Vault/Memory/onboarding-errors.md` records why.
- **`git`.** For cloning the repo, the pull-only update flow, and the commit hooks.

These are the dependencies the vault's scripts actually use; the install path has not yet been exercised on a machine that genuinely lacks any of them, so treat that case as untested rather than assumed to fail.

Paste this to check all three at once:

```bash
for c in bash jq git; do command -v "$c" >/dev/null 2>&1 && echo "ok   $c" || echo "MISS $c"; done
```

Each line should read `ok`, not `MISS`. If any read `MISS`, install that tool before continuing.

Git for Windows does not include `jq`. Install it with your platform's package manager, then open a new terminal so it is on your `PATH`:

| Platform | Command |
|---|---|
| macOS (Homebrew) | `brew install jq` |
| Windows (winget) | `winget install jqlang.jq` |
| Debian / Ubuntu | `sudo apt-get install jq` |

Run the check above again afterwards. These commands come from each package manager's own listing and have not been exercised by the vault's maintainers on a clean machine; if one fails, see [jqlang.org/download](https://jqlang.org/download/).

Get `git` from [git-scm.com/downloads](https://git-scm.com/downloads); macOS and most Linux systems already include `bash`, and Git for Windows installs Git Bash alongside `git`.

---

## Step 0 — Run the install script

After cloning, run once from the vault root:

**Mac / Linux:**
```bash
bash install.sh
```

**Windows:**
```bat
install.bat
```

This automatically blocks push to the upstream template repo (your instance is yours — you can't accidentally push back), activates git hooks (commit + push gates), creates your `.env` file, and seeds your local `Vault/Memory/context.md`. The script verifies `core.hooksPath` resolved before proceeding — if it prints a line starting `[FAIL]` (Windows) or `✗` (Mac / Linux), fix that before continuing.

### What you can and can't change locally

The template flows one direction: maintainer → upstream → your clone. Your clone is read-only for template files.

- **Editable** — `Workspace/` (gitignored — your projects, chats and inbox live here), including any folders you link into it with `/link-folder` (an edit there changes the linked folder itself)
- **Not editable for commit** — everything else (AGENTS.md, CLAUDE.md, `.claude/agents/`, SOPs, settings, etc.)

`.githooks/pre-commit` blocks any commit touching paths outside the editable zone. `.githooks/pre-push` blocks all pushes. If you genuinely need a template change, propose it to the maintainer.

---

## Step 1 — Copy environment file

The installers and the onboarding hook already create `.env` from `.env.example` when it is missing — if you were auto-onboarded, it exists and this step is a no-op. If you need it, type the command below in your own terminal at the vault root; it is for a person to run, not for the agent. It is guarded so re-running it never overwrites a populated `.env` or writes through a broken link, and on macOS and Linux it creates the file readable by your account only (mode 0600); on Windows (Git Bash) the mode has no effect:

```bash
if [ ! -e .env ] && [ ! -L .env ]; then
  (umask 077 && cp .env.example .env)
fi
```

If you already have a `.env` on macOS or Linux, check its permissions (`ls -l .env`), tighten them with `chmod 600 .env` where that suits your setup, and rotate any credential you know was exposed.

Open `.env` and populate credentials for any services you'll use:
- `ANTHROPIC_API_KEY` — **not** required for the vault's own AI team operations, which run through Claude Code's own authentication (a Max, Team or Pro plan, or the key you signed in with — see `README.md` § Requirements). Nothing in this repo reads this variable directly; populate it only if you add something outside Claude Code that calls the Anthropic API on its own.
- Google / Gmail credentials — required if using calendar or email MCP tools
- MCP server tokens (GitHub, Slack, Notion) — add as needed

Never commit `.env` to git.

The hook `.claude/hooks/read-guard.sh` stops Claude reading `.env`, `.envrc` and `.mcp.json` when a tool names them in the usual ways. In Bash it also catches wildcards (`cat .e?v`), names split by quotes (`cat .e''nv`), a flag joined to the name (`-f.env`), rg flags that make it read gitignored files, and recursive grep. The Bash check reads the whole command text, quotes, comments and heredocs included, so a command that only mentions these forms (a commit message that says `grep -r`, an `rm -rf` after a grep) is blocked too; the block message says how to rephrase. It's still a speed bump and won't stop a determined bypass. These gaps are known and accepted: a file name or flag held in a variable or built by `$()` (`f=.env; cat $f`), search tools other than grep and rg (`ack`, `ag`), tree walkers (`find -exec`, `xargs`, `tar`, `cp -r`), interpreter one-liners (Python, Node), libraries that load `.env` themselves, `file://` URLs with a query string, PowerShell syntax, symlinks, unusual backup names (`.env.mine`), a shell profile that turns on `GLOB_DOTS` or `dotglob` (then `cat *` reaches dotfiles), context-mode code (checked by name only), and context-mode batch `commands` sent as objects (recheck this one after each context-mode upgrade). A second round of testing found more ways past the Bash check, also accepted for now: names, flags or command words split or hidden by `$()`, backticks, braces or `${...}` (`gr$()ep -r`, `cat ${:-.e}nv`), zsh glob qualifiers and extended globs (`*(D:a)`, `.*~x`, `set -4`), ugrep's own spellings (`ARGV0=rg`, `--all`, `--depth`), an `--include` that is really something else (`grep -r -e KEY -e --include=x .`), a lookalike letter (`ſ` for `s`), a payload that won't parse as JSON, and a short pattern that runs the hook past its timeout (a timeout lets the command through). Keep real secrets out of the vault folder where you can.

Any new Bash allowlist entry in `read-guard.sh` needs a second person to review it.

---

## Step 2 — Confirm git hooks are active

The install script already wired this. To verify:

```bash
git config --get core.hooksPath
```

Expected output: `.githooks`. If you see nothing, re-run the install script.

Then check the hooks are executable (macOS / Linux):

```bash
ls -l .githooks/pre-commit .githooks/pre-push
```

Expected: an `x` in each mode (e.g. `-rwxr-xr-x`). Google Drive for desktop drops the exec bit on files it syncs down from another device, and git then skips the hook. If the `x` is missing, restore it (macOS / Linux):

```bash
chmod +x .githooks/pre-commit .githooks/pre-push
```

Windows: skip — exec bits do not exist there.

---

## Step 3 — Choose a team naming theme (or keep default)

The vault ships with placeholder role names. You have two options:

**Option A — Keep default (no action needed)**
Default names are already set in `Vault/Memory/theme-name-map.md`. Skip to Step 4.

**Option B — Apply a naming theme (maintainer copy only)**
A theme edits shared template files, which a teammate clone can't commit, and its updates would stop. Teammates keep the theme their maintainer chose.
Ask Sam: `apply a [theme] naming theme to the team` — e.g. Norse mythology, Greek gods, Pokémon.
Sam researches the theme and applies it.
See `Resources/SOPs/Theme SOP.md` for the full workflow.

---

## Step 4 — Bootstrap memory

`Vault/Memory/context.md` was created from the tracked seed (`context.example.md`) by whichever of these ran on your clone: `install.sh` / `install.bat`, or `/onboard` (which also seeds it, for a clone where the installer was skipped). Open `Vault/Memory/context.md` and fill in the `## Session Bootstrap` block:

```markdown
## Session Bootstrap — [YYYY-MM-DD]

- Vault deployed from template
- Theme: [default / name of theme applied]
- Active team size: 3
- Notes: [anything worth remembering from setup]
```

This anchors your local memory for future sessions.

`Workspace/Inbox/Notes.md` was created the same way, from the tracked sample (`Resources/Onboarding/Notes.example.md`), by whichever ran first on your clone — the SessionStart onboarding hook (which also backfills it on an already-onboarded clone), `install.sh` / `install.bat`, or `/onboard` — and it is your personal scratchpad, git-ignored, yours to edit freely, and never overwritten once it exists.

> **`context.md` vs `MEMORY.md`.** `context.md` is your clone's **local** team memory — git-ignored, the write target for the bootstrap entry above and for `/memory-reconcile`. `MEMORY.md` is the shipped, git-tracked **vault-operations index**, maintainer-curated and the same for every install. Never hand-edit `MEMORY.md` for local facts — doing so causes rebase conflicts on `/update`. Both files load into context every prompt.

> **Migrating an existing clone (one-time).** If your clone predates the memory split, local entries you added to `MEMORY.md` are now in the maintainer-owned tracked file and will conflict on your next `/update`. Move them into `Vault/Memory/context.md`, then run `git checkout -- Vault/Memory/MEMORY.md` from the vault root to restore the shipped index. New clones skip this — `context.md` already exists by the time this matters, created by the installer or by `/onboard`.

---

## Step 5 — Populate the repo index (optional but recommended)

If you plan to use repo-backed best practices (Repo Consultation SOP), stage GitHub URLs and run `/import-repos`. On a teammate clone, stage them in `Resources/Git/IMPORT.local.md`; maintainers keep using `Resources/Git/IMPORT.md`.

See `Resources/SOPs/Repo Setup SOP.md` for how the import works and which files it writes.

If you plan to use doc-URL references instead (or as well), drop documentation URLs into `Resources/Refs/IMPORT.local.md` on a teammate clone (maintainers keep using `Resources/Refs/IMPORT.md`) and run `/import-ref` — see `Resources/Refs/IMPORT.md`'s header for the expected format.

---

## Step 6 — Verify the vault

Ask Sam: `check the roster` — Sam will confirm the 3 named team members (Sam, Odin and Quinn) are present, and that the 2 persona files (`senior-adviser.md`, `qa-compliance-reviewer.md`) are correctly linked. Specialist work runs as helpers with skills, so it needs no roster check.

---

## You're ready

Start any session by addressing Sam directly or just typing your request. Sam routes everything.

```
@Sam I need to [task]
```

Or just describe what you need — Sam will intercept and route.

---

## Key files for ongoing reference

| File | Purpose |
|------|---------|
| `AGENTS.md` | System bible — how Sam and the team work |
| `Vault/Memory/MEMORY.md` | Persistent cross-session memory |
| `Vault/Memory/theme-name-map.md` | Current name → role mapping |
| `Resources/SOPs/` | All standard operating procedures |

---

## Appendix — Caveman Mode (optional)

Caveman mode reduces Claude's output tokens by ~65% by stripping filler, articles, and pleasantries while keeping full technical accuracy. The recommended default is **lite** — terse but readable. Auto-onboarding installs this automatically; the manual install is documented here for completeness.

### Install

The vault's `.claude/settings.json` declares the caveman marketplace and enables the plugin — Claude Code prompts to install it when you trust the folder. `autoUpdate` is `false`, matching every other declared marketplace (see the accepted-risk note below) — update it manually with `/plugin marketplace update` when you want the latest. Manual install, if the prompt was dismissed:

```
claude plugin marketplace add JuliusBrussee/caveman && claude plugin install caveman@caveman
```

> The old standalone-hooks installer (`hooks/install.sh` / `hooks/install.ps1`) no longer exists upstream — the plugin is the only supported install path.

### Levels

| Command | Style |
|---------|-------|
| `/caveman lite` | Drop filler, keep grammar. Professional but no fluff. |
| `/caveman` | Drop articles, fragments OK. Default grunt mode. |
| `/caveman ultra` | Maximum compression. Telegraphic. |

Set lite as default per session with `/caveman lite`. Repo & docs: [github.com/JuliusBrussee/caveman](https://github.com/JuliusBrussee/caveman).

---

## Appendix — Recommended plugins

Claude Code installs the recommended plugins itself, at the trust prompt; onboarding never installs one. When a declared plugin is missing, the session-start hook shows you the exact `/plugin` commands once, after answering your first message, and asks again 30 days later. The canonical, current roster — plugin IDs, marketplace sources, and enabled state — lives in `.claude/settings.json` (`extraKnownMarketplaces` + `enabledPlugins`); do not restate it here. If you onboarded manually or a plugin failed, `.claude/commands/onboard.md` Step 8 gives the exact `/plugin marketplace add` + `/plugin install` command pair for each declared plugin.

**herdr** ([herdr.dev](https://herdr.dev)) — optional, and **not** installed or version-checked by this vault. Onboarding used to install it automatically; that step was removed, so install it yourself from [herdr.dev/docs/install](https://herdr.dev/docs/install/) if you want it. Day-to-day usage, the concept model, and troubleshooting live in the [Herdr SOP](../SOPs/Herdr%20SOP.md).

Restart Claude Code after any plugin install.

**Plugin version check.** Once a day, at session start, `.claude/hooks/session-start-plugin-versions.sh` compares each enabled plugin with its upstream marketplace and tells you which ones are behind, with the update commands to run. It only warns. It never updates anything, it says nothing when everything is current or the network is down, and it skips caveman because that marketplace explicitly sets `autoUpdate: false`. To check again before the day is up, delete `Vault/Memory/.plugin-version-check-state`. To turn it off, remove the hook's entry from `hooks.SessionStart` in `.claude/settings.json`. Failures go to `Vault/Memory/plugin-version-check-errors.md`.

### Accepted risk — unpinned third-party code paths

Every marketplace in `.claude/settings.json` `extraKnownMarketplaces` sourced from GitHub (`context-mode`, `caveman`, `anthropic-agent-skills`) tracks its repo's default branch at HEAD, not a pinned commit or tag. None of the three publishes tags, and commit-SHA refs were tested and rejected by the clone mechanism (`git clone --branch <sha>` fails), so branch-at-HEAD is the only option. `autoUpdate` is explicitly `false` on the caveman entry (previously `true`); the other two entries omit the key, which defaults to `false`. Either way, a fresh trust-prompt install always uses whatever is at HEAD at trust time, and updates only happen when a maintainer explicitly runs `/plugin marketplace update`.

**Privileged installs during `/onboard` — removed rather than accepted.** Earlier versions of `.claude/commands/onboard.md` Step 7 auto-installed Node.js on the user's behalf: on macOS by piping `https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh` into `/bin/bash` at a moving HEAD, and on Linux with `sudo apt-get install -y nodejs npm`. Neither was reviewable before it ran and neither was recorded here. Both are now gone: Step 7 tells the user how to install Node.js and skips Caveman if they have not, because Caveman is an optional token-saving plugin and installing a system-wide package manager to enable it is out of proportion. Windows still uses `winget`, which needs no privilege escalation and pipes nothing into a shell. The onboarding path no longer escalates privilege anywhere. The last exception was a `sudo -n` move that placed a downloaded binary in `/usr/local/bin`, and it went when that binary's onboarding step was removed (see `Vault/Logs/CHANGELOG-Archive.md`). The GitHub CLI (`gh`) is no longer used anywhere in onboarding either.

The daily template pull adds no privilege escalation — it is plain git against the template repository. `update.sh --unattended`, run by the SessionStart hook once a day at most, only fires when the vault is already on `local/main` with a clean working tree — plus every commit on local `main` also present on `local/main` (a `main` left ahead of `origin/main` by such commits is first moved back to the template's history, which loses nothing), no rebase or merge already in progress, network reachable, no other session holding the update lock, and not a maintainer clone (`CLAUDE_TEMPLATE_MAINTAINER=1` skips it outright). When those hold, it fast-forwards `main` to `origin/main` and rebases `local/main` on top. A conflicting rebase is cancelled automatically and `main` is reset to where it stood before the update (or, if the run first realigned a `main` that was ahead of `origin/main`, to that realigned point, its merge base with `origin/main`, which loses nothing because those commits are on `local/main`), with the conflicting files listed in the session context — unlike interactive `/update`, which deliberately leaves the repo mid-rebase for you to resolve. Run `/update` when you're ready to resolve it interactively. If that automatic recovery itself fails, a `RECOVERY FAILED` line is reported in the session context instead.

The trade-off accepted in its place: each repo's HEAD commit was reviewed (see per-row date below) and recorded below. Anyone auditing what code actually ran can diff against these SHAs; anyone updating a marketplace should re-review and update this list.

| Repo | Reviewed HEAD SHA | Reviewed |
|------|--------------------|----------|
| mksglu/context-mode | `f267bdae970f0b01652a2ab413793318ed02065a` | 2026-07-06 |
| JuliusBrussee/caveman | `0d95a81d35a9f2d123a5e9430d1cfc43d55f1bb0` | 2026-07-06 |
| anthropics/skills | `9d2f1ae187231d8199c64b5b762e1bdf2244733d` | 2026-07-06 |

**Retired marketplace — `coreyhaines31/marketingskills`.** Removed from `extraKnownMarketplaces` on 04/09/2026 (plan 121, maintainer decision of 03/09/2026). Its plugin, `marketing-skills@marketingskills`, had already been unbundled from `enabledPlugins`, onboarding and `REQUIRED_KEYS` on 04/08/2026 (`Vault/Logs/CHANGELOG-Archive.md` entry "(#263)"), and nothing in the roster depended on the registration. It is now a two-command local opt-in rather than one: `/plugin marketplace add coreyhaines31/marketingskills` then `/plugin install marketing-skills@marketingskills`. A clone that already registered the marketplace keeps that registration — it is local Claude Code state (`~/.claude/plugins/known_marketplaces.json`), not something this repository controls — and `/plugin marketplace remove marketingskills` clears it. If you would rather declare it in git-ignored `.claude/settings.local.json` under `extraKnownMarketplaces`: the Claude Code docs state that list-valued keys such as `permissions.allow` merge across settings files, but do not say how an object-valued key like `extraKnownMarketplaces` combines, so after adding it run `/plugin marketplace list` and confirm the three template marketplaces (`context-mode`, `caveman`, `anthropic-agent-skills`) are still registered — if any are missing, copy the template's full `extraKnownMarketplaces` block into the local file alongside your addition (docs checked 04/09/2026).

**Retired marketplace — `thedotmack/claude-mem`.** Removed from `extraKnownMarketplaces` and `enabledPlugins` on 21/12/2026 (maintainer decision of 18/12/2026), together with its `tier2_plugin_claude_mem` onboarding key and its `/onboard` install step. It added about 2,500 tokens at every session start, plus around 20 skills and 14 tools; v17.13.0 installs incompletely; and on 30/09/2026 it went missing from the install record on two machines. Nothing in the vault used it: `/recall` and the [Memory Protocol SOP](../SOPs/Memory%20Protocol%20SOP.md) read vault files, and `/queue` keeps its status in the queue file. To clean up a clone, delete any `"claude-mem@thedotmack": false` override and any `mcp__plugin_claude-mem_mcp-search__*` permission from `.claude/settings.local.json`, then run `claude plugin uninstall claude-mem@thedotmack`.

**Maintainer only.** Disabling any plugin listed here requires removing its matching `tier2_plugin_<name>` entry from `REQUIRED_KEYS` in `.claude/hooks/session-start-onboarding.sh` in the same change — a `REQUIRED_KEYS` entry that can never become true makes onboarding re-fire every session, forever.

This is the single place this SHA list is recorded — other docs link here rather than restating it.

### What enabling a plugin grants

Five plugins are enabled by default in `.claude/settings.json` `enabledPlugins`. Two are third-party (`context-mode`, `caveman`); three are Anthropic's own — `document-skills@anthropic-agent-skills` (from `anthropics/skills`), plus `skill-creator` and `frontend-design` (from `claude-plugins-official`). They install at the trust prompt, before the user has reviewed anything.

`higgsfield` (from `higgsfield-ai/skills`) was removed from the roster on 30/09/2026 and is now optional: install it yourself if you want it. See `.claude/commands/onboard.md` § Optional plugins (install yourself).

`obsidian` (from `kepano/obsidian-skills`) was removed on 17/11/2026 (plan 179), along with the vault's Obsidian setup.

A Claude Code plugin, once enabled, can register hooks via its own `hooks/hooks.json`, place executables where the Bash tool can reach them, and run background processes. This is a statement of capability, not an accusation against any specific plugin in the roster above. In practice, enabling a plugin is a trust decision of the same weight as running its install script — the marketplace SHA table above is the record of what was reviewed for each one.

**To opt out (maintainer only).** On a teammate copy, don't make this edit: `.claude/settings.json` and `.claude/hooks/session-start-onboarding.sh` belong to the template, so the change can't be committed there, and the daily pull skips and `/update` stops while it is in place. Ask the maintainer to change the template instead. Declining a plugin's setup reminder only stops the reminder; it doesn't turn the plugin off.

On the maintainer's copy, set the plugin to `false` in `.claude/settings.json` `enabledPlugins`, and in the same change remove its `tier2_plugin_<name>` entry from `REQUIRED_KEYS` in `.claude/hooks/session-start-onboarding.sh`, as the disabling paragraph above says. For every `tier2_plugin_*` plugin, that is the only roster site to edit: since plan 128 the hook derives its install check, the migration branch's key list and the flag→step map from `REQUIRED_KEYS`. A stale entry makes onboarding re-fire every session, forever, and `Vault/Scripts/validate.sh` Check 14 fails on it. `superpowers` was exactly this case from 17/07/2026 until plan 060 fixed it. Caveman is the one exception: its key is `tier2_caveman`, not a `tier2_plugin_*` key, so it also appears by name in the hook's `SKIPPABLE_KEYS`, install-check loop, Step 7 case line and flag→step map.

---

## Appendix — Remote Control (optional)

Remote control lets you drive a running Claude Code session from claude.ai on the web or the mobile app — start a task, steer it mid-flight, or approve a prompt from your phone while the session is live on your machine.

It is on by default. The vault ships with `remoteControlAtStartup: true` in `.claude/settings.json`, and clones inherit that setting via the install script. Nothing extra to configure.

### Settings at a glance

| Setting | File | Value | Effect |
|---------|------|-------|--------|
| `remoteControlAtStartup` | `.claude/settings.json` | `true` | Starts remote-control listener when Claude Code launches |
| `claudeCode.useTerminal` | `.vscode/settings.json` | `true` | Launches Claude in the VS Code integrated terminal, which is required for the startup flag to fire |

The VS Code entry matters: Claude Code's native panel mode bypasses the terminal startup sequence, so `remoteControlAtStartup` would silently do nothing without it. With `useTerminal: true`, the flag fires as expected.

### One manual prerequisite

The setting wires up the listener, but it can only route to your session if you are signed into the same claude.ai account in the browser or app. That's the only step that can't be automated — sign in once and it stays put.

### Managing it

To check status or turn remote control off for the current session, run `/remote-control`.
