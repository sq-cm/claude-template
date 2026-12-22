# Claude Team Workspace Template

**A governance framework for AI-assisted work.** One orchestrator receives every request, routes it to a helper loaded with the right skill, and runs it through quality checkpoints before the output reaches you — all within a single coordinated session. Three named roles (Sam, Odin and Quinn) are how you address the team, not a promise of agents running in parallel.

---

## What this is

Most AI setups give you one assistant with no governance layer. This gives you a structured pipeline — routing, specialist roles, and checkpoints — modelled as a team so you can address it naturally.

The **Orchestrator** is the single point of contact for every request. They do small work themselves and route the rest to the right specialist: SEO audits go to a helper with the `seo` skill, brand copy goes to a helper with the `copywriting` skill, UX reviews go to a helper with the `ux-design` skill. The two reviewers, the Senior Adviser and the QA Compliance Reviewer, each have a persona file defining their remit, constraints and relationships.

The team grows with you. When you hit a capability gap, the Orchestrator adds a skill with the `write-a-skill` skill rather than a new persona. No new infrastructure needed — just new files.

Quality gates are built in too. A frontier-model advisor — the **Senior Adviser** — is consulted at checkpoints on risky work, catching problems before they reach you.

---

## Quick start

Before you start, you need `bash`, `jq` and `git`. [Prerequisites](Resources/Onboarding/SETUP.md#prerequisites) has a one-line check and the install commands.

1. Clone this repo
2. Run the installer once from the vault root: `bash install.sh` on Mac or Linux, `install.bat` on Windows
3. Open the folder as your working directory in [Claude Code](https://claude.ai/code)
4. Run `/onboard` — this locks the repo to pull-only (your local changes stay local) and completes first-time setup
5. Say hello:

```
Hi, what can the team help me with today?
```

That's it. Sam responds immediately. No API keys to wire up.

**New users: start with [Resources/Onboarding/team-onboarding-guide.md](Resources/Onboarding/team-onboarding-guide.md)** — how to talk to the team, what the skills cover, sample workflows.

Maintainers/ops: see [Resources/Onboarding/SETUP.md](Resources/Onboarding/SETUP.md) for install script, secrets hygiene, git hooks, theme application, repo index, and the recommended plugin roster (see `.claude/settings.json` `enabledPlugins`).

---

## How it works

Every request goes to the Orchestrator first, who hands it to the right specialist. Client work then passes a QA Gate (PASS, FLAGGED or BLOCKED) before it lands in `03 Deliverables/`, while small, reversible work is done by the main session itself and lands in `02 Working/` — or, when a `/chat` folder is active, into that chat's `outputs/`.

A job gets at most two reviews. The Orchestrator names them when the job comes in, and you can overrule it:

- **Not risky, not client work** — no review.
- **Risky, not client work** — the Senior Adviser checks the plan (Checkpoint A) and the finished work (Checkpoint B).
- **Client work** (headed for `03 Deliverables/`) — Checkpoint A only if it is risky, then the QA Gate; no Checkpoint B.

A job is risky when it changes a rule file or guard, can't be taken back (send, publish, delete, spend), or, for client work, makes a claim in a regulated area or is a foundation piece later work builds on. Full rule: [Advisor Checkpoints SOP](Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint.

**Key files:**
- `AGENTS.md` — the orchestrator's brain; defines the Orchestrator's rules: small work, routing, checkpoints and the QA Gate (the team list is in `Vault/Memory/theme-name-map.md`)
- `.claude/agents/[role].md` — the two reviewer personas (Senior Adviser, QA Compliance Reviewer): identity, remit, constraints, relationships
- `Resources/SOPs/` — standard operating procedures for checkpoints, repo consultation, project folder structure, theming
- `Vault/Scripts/validate.sh` — read-only consistency checks (roster ↔ theme map, persona pins, links, CHANGELOG ↔ PRs); run before every template PR
- `Vault/Memory/` — persistent memory: `context.md` (this clone, git-ignored) and `MEMORY.md` (shipped index); each project also carries its own `CONTEXT.md` and `HISTORY.md`
- `.claude/skills/` — reusable skill modules: brainstorming, HyperFrames video rendering, the /teach tutor, cinema prompt skills, and more; see `.claude/skills/README.md` for the full catalog
- `.claude/output-styles/` — optional reply styles (ELI5, ASD-STE100) switched with the built-in `/output-style` command; a style reshapes how replies read but yields to skills and project rules
- `CHANGELOG.md` — append-only log of shipped template changes; your upgrade reference when pulling updates via `/update`

See ["Who this is for"](Resources/Learn/index.html) on the Learn page for who this vault is for and what each role gets out of it.

---

## The team

| Role | Description |
|------|------|
| [Orchestrator](AGENTS.md) | Routes requests, manages the roster, does small work itself |
| [QA Compliance Reviewer](.claude/agents/qa-compliance-reviewer.md) | Quality gates — reviews deliverables before they reach the client |
| [Senior Adviser](.claude/agents/senior-adviser.md) | Checkpoint reviewer — consulted on risky work: before it starts and, unless it is client work, after it is finished |

Research, SEO, analytics, brand, content, copy, legal copy, visual direction and UX design are skills, not personas: [`market-research`](.claude/skills/market-research/SKILL.md), [`seo`](.claude/skills/seo/SKILL.md), [`analytics-reporting`](.claude/skills/analytics-reporting/SKILL.md), [`brand-strategy`](.claude/skills/brand-strategy/SKILL.md), [`content-strategy`](.claude/skills/content-strategy/SKILL.md), [`copywriting`](.claude/skills/copywriting/SKILL.md), [`legal-copy`](.claude/skills/legal-copy/SKILL.md), [`visual-direction`](.claude/skills/visual-direction/SKILL.md) and [`ux-design`](.claude/skills/ux-design/SKILL.md). The Orchestrator runs them or hands them to a plain helper; a `legal-copy` job always runs in a plain helper, and a claim review runs in a fresh helper that did not write the copy.

---

## Customising

**Rename the workspace:**
Duplicate this folder, rename it `Claude - [YourCompany]`, and open that copy in Claude Code. Any edit you make to `AGENTS.md` or `CLAUDE.md`, persona files, or `Vault/Scripts/validate.sh` is local-only: `.githooks/pre-commit` blocks it from being committed back to the template, which is deliberate (the clone is read-only for template files; see [SETUP.md](Resources/Onboarding/SETUP.md)). To change a persona's model or effort, use a local choice instead of editing the file (§ Requirements).

**Add a capability (maintainer copy only):**
Tell the Orchestrator you have a capability gap. It adds a skill with the `write-a-skill` skill.

**Apply a theme (maintainer copy only):**
Rename the team to match a theme of your choice (Greek myths, Studio Ghibli, etc.):
> "Set theme to [your theme]"

The Orchestrator will preview changes and ask for confirmation before touching anything. Full rollback map saved to `Vault/Memory/`.

---

## Requirements

- [Claude Code](https://claude.ai/code) — the CLI or desktop app
- Access to Claude models. @{QAComplianceReviewer} runs on `claude-opus-5-6` at `effort: xhigh`, its pin since 22/12/2026. Only @{SeniorAdviser} runs on **Claude Fable 5.2** (`claude-fable-5-2`) at `effort: high`, its pin since 10/11/2026 (see the [Persona Template SOP](Resources/SOPs/Persona%20Template%20SOP.md) § Model assignment). On Team plan Standard seats Fable needs usage credits: without Fable access you cannot run Advisor Checkpoints on the template pin, and the Odin Fallback SOP excludes credit errors. The QA Gate itself does not need Fable credits. Each clone can choose its own model and effort per persona. Choices live in `Vault/Config/model-choices.local.md`, which git ignores, one `<RoleToken>: <model> <effort>` line each. Without Fable access, run `bash Vault/Scripts/model-choices.sh set SeniorAdviser claude-opus-5-6 xhigh`; `/onboard` asks "Do you have Fable access?" and sets this line for you on a no. Other commands: `set <RoleToken> default` drops a choice, `status` shows the template value next to each choice, and `apply` and `unapply` write or remove the choices. Allowed models are `claude-sonnet-5-6`, `claude-opus-5-6` and `claude-fable-5-2`. A persona file with a choice is marked skip-worktree, so `git status` stays clean and the file can't be committed by accident. `/update` takes the choices out before it moves branches and puts them back at the end, and the SessionStart hook re-applies them each session. While a rebase or merge is in progress, for example after `/update` stops on a conflict, `apply` changes nothing, so `git rebase --abort` still works; the next session after the rebase ends puts the choices back. Validator Check 10 reads the staged copy of each persona file, so a local choice never trips its counts.
- A POSIX shell and `bash`. On Windows this means Git Bash, which ships with Git for Windows. The vault's hooks are bash scripts, and `.claude/settings.json` invokes them through a shell expression that needs a POSIX shell to evaluate before it needs `bash` itself.
- `jq`. Required by the vault's hooks and the validator, including the hook that runs first-time setup. Without it, auto-onboarding is skipped and `Vault/Memory/onboarding-errors.md` records why.
- `git`. For cloning the repo, the pull-only update flow, and the commit hooks.
- No external API keys required for basic use
- Optional: HyperFrames video rendering (the `brand-visuals` skill's programmatic motion lane) needs Node.js 22+ and FFmpeg. A few other skills need Node.js or FFmpeg too; [dependencies.md](Resources/Onboarding/dependencies.md) lists each one
- Be aware: once a day at most, and only when the vault is already on `local/main` with a clean working tree (plus a few narrower preconditions — see [SETUP.md § Accepted risk](Resources/Onboarding/SETUP.md)), a SessionStart hook fast-forwards `main` from the template repo and rebases your `local/main` on top; otherwise that pull skips and tries again next day. A conflicting rebase is cancelled automatically and `main` is reset back to before the run; run `/update` to resolve it interactively. If that automatic recovery itself fails, a `RECOVERY FAILED` line is reported in the session context.
- Be aware: a Stop hook saves every turn (your prompt and the reply, in full) as plain text under `Vault/Logs/Sessions/Captures/`. The folder is git-ignored, but it syncs to Google Drive when the vault lives there. `/recall` searches these files. Common secret formats are masked before a turn is written; the masking works by pattern and misses unusual formats, so do not paste passwords or keys into a prompt. Cleanup is best-effort: when the hook saves the first turn of a new session, it deletes whole capture files that were last modified more than 90 days ago. A resumed session adds to its existing file and updates that file's last-modified date (the date in its name stays the same), so old turns in a resumed session can stay longer than 90 days, and nothing is deleted until a new session saves a turn. You can delete any capture sooner. The hook has no off switch. Separately, Claude Code keeps its own transcript of each session in your home folder, by default under `~/.claude/projects/`. Those transcripts are not masked, and they sit outside the vault, so they do not sync to Google Drive with it and the capture cleanup above does not apply to them. This vault sets `cleanupPeriodDays` to 365 in `.claude/settings.json`, a one-year retention period in place of Claude Code's default 30 days; sessions started or last continued in Claude Desktop or Cowork are kept past that by default. You can delete any transcript by hand sooner.

These are the dependencies the vault's scripts actually use, confirmed by reading the scripts themselves; the install path has not yet been exercised on a machine that genuinely lacks any of them, so treat that case as untested rather than assumed to fail.

---

## Repo layout

```
Claude - TEMPLATE/
├── .claude/
│   ├── agents/                        ← persona files for the 2 reviewers
│   ├── commands/                      ← slash commands (/onboard, /update, /handoff-save, /handoff-load, …)
│   ├── hooks/                         ← SessionStart / UserPromptSubmit bash hooks
│   ├── output-styles/                 ← reply styles (ELI5, ASD-STE100); switch with /output-style
│   ├── skills/                        ← 53 reusable skill modules (see its README.md)
│   └── settings.json                  ← permissions, hooks, enabledPlugins
├── Workspace/                         ← your work, notes and chats (git-ignored except the Template and READMEs)
│   ├── Projects/
│   │   ├── YYYY-MM-DD-<name>/         ← one folder per piece of work; CONTEXT.md + HISTORY.md travel with it
│   │   └── Template/                  ← blank project scaffold (copy when starting new work)
│   ├── Chats/                         ← per-conversation folders, created via /chat
│   ├── Inbox/                         ← your scratchpad (Notes.md) and staging for unrouted material
│   └── <linked folder>                ← optional links to outside folders, made with /link-folder
├── Resources/
│   ├── Build Standards/               ← extracted technical build standards
│   ├── Git/                           ← cloned reference repos (git-ignored)
│   ├── Refs/                          ← indexed documentation references (INDEX.md + IMPORT.md)
│   ├── Learn/                         ← interactive onboarding guide (index.html)
│   ├── Onboarding/                    ← SETUP.md, team-onboarding-guide.md, dependencies.md, …
│   ├── Research/                      ← role and domain research briefs
│   └── SOPs/                          ← Advisor Checkpoints, Repo Consultation, etc.
├── Vault/                             ← persistent internal storage (full map: Vault/README.md)
│   ├── Archive/                       ← retired projects and personas
│   ├── Config/                        ← per-clone model and effort choices (git-ignored)
│   ├── Learning/                      ← personal /teach workspaces (git-ignored)
│   ├── Logs/                          ← session captures and handoffs (git-ignored), clone and import failure logs, CHANGELOG-Archive.md (older changelog months)
│   ├── Memory/                        ← persistent session memory
│   ├── Plans/                         ← /improve audit plans (git-ignored)
│   ├── Queues/                        ← /queue session queue files (git-ignored)
│   ├── Rules/                         ← all-agents.md — rules for every agent
│   ├── Scripts/                       ← validate.sh — the consistency checker
│   └── Specs/                         ← brainstorming design specs (git-ignored)
├── AGENTS.md                          ← orchestrator rules (roster: Vault/Memory/theme-name-map.md)
├── CLAUDE.md                          ← stub (@Vault/Rules/all-agents.md): rules for every agent
├── README.md                          ← this file
├── CHANGELOG.md                       ← shipped-change log (upgrade reference)
├── install.sh / install.bat           ← installer scripts for new team members
├── .env.example                       ← API key template
└── .mcp.json.example                  ← project MCP servers (optional, copy to .mcp.json)
```

---

## Licence

MIT. Fork it, adapt it, theme it, extend it.

---

## Contributing

Issues and PRs welcome. If you build a new SOP or skill worth sharing — open a PR with a brief description of what it covers and why.
