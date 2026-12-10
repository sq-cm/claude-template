# Claude Team Workspace Template

**A governance framework for AI-assisted work.** One orchestrator receives every request, routes it to the right specialist persona, and runs it through quality checkpoints before the output reaches you — all within a single coordinated session. The 28-role roster is how you address the team, not a promise of agents running in parallel.

---

## What this is

Most AI setups give you one assistant with no governance layer. This gives you a structured pipeline — routing, specialist roles, and checkpoints — modelled as a team so you can address it naturally.

The **Orchestrator** is the single point of contact for every request. They never do the work themselves. Instead, they route each task to the right specialist: SEO audits go to the SEO Specialist, brand copy goes to Finn, UX reviews go to Jordan. Each team member has a detailed persona file defining their expertise, voice, constraints, and relationships.

The team grows with you. When you hit a capability gap, a built-in **hiring pipeline** kicks in: the Senior Researcher researches the role, the HR Lead builds the persona, the Orchestrator announces the new hire and updates the roster. No new infrastructure needed — just new files.

Quality gates are built in too. A frontier-model advisor — the **Senior Adviser** — is consulted at checkpoints before and after substantive work, catching problems before they reach you.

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

**New users: start with [Resources/Onboarding/team-onboarding-guide.md](Resources/Onboarding/team-onboarding-guide.md)** — how to talk to the team, what each persona does, sample workflows. Want to see the team work before setting anything up? Skim a finished demo in [Resources/Onboarding/Demos/](Resources/Onboarding/Demos/README.md).

Maintainers/ops: see [Resources/Onboarding/SETUP.md](Resources/Onboarding/SETUP.md) for install script, secrets hygiene, git hooks, theme application, repo index, and the recommended plugin roster — including Caveman mode, which auto-installs by default (see `.claude/settings.json` `enabledPlugins`).

---

## How it works

![How a request moves through the team: message → Orchestrator → specialist → checkpoints → QA Gate → deliverable](Resources/Assets/how-it-works.svg)

Every request goes to the Orchestrator first, who hands it to the right specialist. Durable work then passes Senior Adviser checkpoints and a QA Gate (PASS, FLAGGED or BLOCKED) before it lands in `03 Deliverables/`, while light, reversible work takes the Fast-Path Lane straight to `02 Working/` — or, when a `/chat` workspace is active, into that chat's `outputs/`.

**Key files:**
- `AGENTS.md` — the orchestrator's brain; defines the Orchestrator's rules, the hiring pipeline, checkpoint protocol, and the active team roster
- `.claude/agents/[role].md` — each team member's persona: identity, expertise, constraints, relationships
- `Resources/SOPs/` — standard operating procedures for checkpoints, repo consultation, project folder structure, theming
- `Vault/Scripts/validate.sh` — 24 read-only consistency checks (roster ↔ theme map, persona pins, links, CHANGELOG ↔ PRs); run before every template PR
- `Vault/Memory/` — persistent memory: `context.md` (this clone, git-ignored) and `MEMORY.md` (shipped index); each project also carries its own `CONTEXT.md` and `HISTORY.md`
- `.claude/skills/` — reusable skill modules: brainstorming, html-deliverable, HyperFrames video rendering, the /teach tutor, cinema prompt skills, and more; see `.claude/skills/README.md` for the full catalog
- `.claude/output-styles/` — optional reply styles (ELI5, ASD-STE100) switched with the built-in `/output-style` command; a style reshapes how replies read but yields to skills and project rules, and wins over the caveman plugin's register
- `CHANGELOG.md` — append-only log of shipped template changes; your upgrade reference when pulling updates via `/update`

See ["Who this is for"](Resources/Learn/index.html) on the Learn page for who this vault is for and what each role gets out of it.

---

## The team

| Role | Description |
|------|------|
| [Orchestrator](AGENTS.md) | Routes all requests, manages the roster, never does task work |
| [HR Lead](.claude/agents/hr-lead.md) | Builds new team member personas from the Senior Researcher's briefs |
| [Senior Researcher](.claude/agents/senior-researcher.md) | Researches roles before any new hire; writes role briefs |
| [SEO Specialist](.claude/agents/seo-specialist.md) | Audits, keyword strategy, technical SEO, Search Console analysis |
| [Webflow Developer](.claude/agents/webflow-developer.md) | Custom code embeds, JS interactions, CSS beyond Webflow's style panel |
| [Visual AI Producer](.claude/agents/visual-ai-producer.md) | AI image generation, prompt engineering, visual asset delivery |
| [Copywriter](.claude/agents/copywriter.md) | Ad copy, landing pages, emails, social captions, website copy |
| [Brand Strategist](.claude/agents/brand-strategist.md) | Positioning, voice architecture, messaging frameworks, brand governance |
| [Content Strategist](.claude/agents/content-strategist.md) | Content architecture, audits, editorial planning, briefs, measurement |
| [UX/UI Designer](.claude/agents/ux-ui-designer.md) | IA, wireframing, interaction design, UX writing, Figma handoff |
| [Social Media Manager](.claude/agents/social-media-manager.md) | Publishing, scheduling, community management, platform analytics |
| [Video and Motion Producer](.claude/agents/video-motion-producer.md) | AI video generation, motion graphics, reels, animated assets |
| [Analytics and Reporting Specialist](.claude/agents/analytics-reporting-specialist.md) | Dashboards, performance reporting, attribution, data quality |
| [Creative Technologist](.claude/agents/creative-technologist.md) | Multi-step AI pipelines, prompt systems, structured output schemas |
| [Automation Architect](.claude/agents/automation-architect.md) | Workflow automation, n8n/Make/Zapier, API and webhook integrations |
| [QA Compliance Reviewer](.claude/agents/qa-compliance-reviewer.md) | Quality gates — reviews deliverables before they reach the client |
| [Project Manager](.claude/agents/project-manager.md) | Delivery tracking, pipeline status, handoff coordination, timelines |
| [Creative Director](.claude/agents/creative-director.md) | Campaign concepts, creative territories, cross-channel coherence |
| [Email Developer](.claude/agents/email-developer.md) | HTML email production, ESP integration, multi-client rendering |
| [Competitive Intelligence Specialist](.claude/agents/competitive-intelligence-specialist.md) | Competitor tracking, battlecards, win/loss synthesis, landscape analysis |
| [Market Research Specialist](.claude/agents/market-research-specialist.md) | Primary/secondary research, audience insights, survey design, market sizing |
| [Business Analyst](.claude/agents/business-analyst.md) | Brief and RFQ qualification — gap analysis, scope definition, go/no-go framing |
| [Meta Ads Specialist](.claude/agents/meta-ads-specialist.md) | Meta paid social — ad specs, compliance review, campaign performance interpretation |
| [Mobile Developer](.claude/agents/mobile-developer.md) | Cross-platform iOS/Android apps with Expo and React Native, EAS build/submit, store delivery |
| [Legal and Compliance Writer](.claude/agents/legal-compliance-writer.md) | Drafts T&Cs, privacy policies, disclaimers, NDAs across AU/US/EU — pre-counsel drafts for human lawyer review, never legal advice |
| [AI Cinema Showrunner](.claude/agents/cinema-showrunner.md) | World bible, character continuity, shot sequencing — specs the narrative AI-film pipeline |
| [AI Stills Director](.claude/agents/stills-director.md) | Higgsfield still prompts — character face locks, outfit refs, 6-panel sheets, scene plates |
| [AI Seedance Director](.claude/agents/seedance-director.md) | Seedance video prompts — frame maps and subject locks for shot-to-shot character consistency |
| [Senior Adviser](.claude/agents/senior-adviser.md) | Checkpoint reviewer — consulted before and after durable work |

---

## The hiring pipeline

The team is not fixed. When a capability gap appears:

1. The **Orchestrator** identifies the gap and asks your permission to hire
2. The **Senior Researcher** researches the role — skills, knowledge domains, collaboration patterns, failure modes
3. The **HR Lead** reads the Senior Researcher's brief and writes a full persona file
4. The **Orchestrator** announces the hire and updates the team roster in `Vault/Memory/theme-name-map.md` (`AGENTS.md` only points to it)

The new team member is immediately available. No code changes, no config — just a new markdown file.

---

## Sample projects

`Resources/Onboarding/Demos/` contains 5 half-finished sample projects. Each teaches a different workflow layer. Work through them after setup to learn the system by doing.

| # | Project | Teaches |
|---|---------|---------|
| 1 | Bloom Bakery - SEO Audit | Standard audit pipeline (Alex → Quinn → 03 Deliverables) |
| 2 | Meridian Law - Homepage UX Review | Cross-functional handoff + WCAG compliance |
| 3 | NovaStar Gym - Social Media Calendar | Multi-specialist creative (Sage → {SocialMediaManager} → Cleo) |
| 4 | Thornwood Coffee - Brand Copywriting | {SeniorAdviser} Checkpoint A+B + repo consultation |
| 5 | Velora Studio - Hire Paid Media Specialist | Full hiring pipeline end-to-end |

Each project has a `README.md` with learning objectives and completion steps.

---

## Customising

**Rename the workspace:**
Duplicate this folder, rename it `Claude - [YourCompany]`, and open that copy in Claude Code. Any edit you make to `AGENTS.md` or `CLAUDE.md`, persona files, or `Vault/Scripts/validate.sh` is local-only: `.githooks/pre-commit` blocks it from being committed back to the template, which is deliberate (the clone is read-only for template files; see [SETUP.md](Resources/Onboarding/SETUP.md)).

**Add a team member (maintainer copy only):**
Tell the Orchestrator you have a capability gap. The hiring pipeline handles the rest.

**Remove a team member (maintainer copy only):**
Tell the Orchestrator to archive them. The Orchestrator moves the persona file to `Vault/Archive/` and removes them from the roster.

**Apply a theme (maintainer copy only):**
Rename the team to match a theme of your choice (Greek myths, Studio Ghibli, etc.):
> "Set theme to [your theme]"

The Orchestrator will preview changes and ask for confirmation before touching anything. Full rollback map saved to `Vault/Memory/`.

---

## Requirements

- [Claude Code](https://claude.ai/code) — the CLI or desktop app
- Access to Claude models. Twenty-seven personas run on `claude-opus-5-5`, @{QAComplianceReviewer} among them since 12/11/2026. Only @{SeniorAdviser} runs on **Claude Fable 5.2** (`claude-fable-5-2`), its pin since 10/11/2026 (see the [Persona Template SOP](Resources/SOPs/Persona%20Template%20SOP.md) § Model assignment). On Team plan Standard seats Fable needs usage credits: without Fable access you cannot run Advisor Checkpoints, including @{QAComplianceReviewer}'s own consults of @{SeniorAdviser}, and there is no fallback for this (the Odin Fallback SOP excludes credit errors). The QA Gate itself does not need Fable credits. If you set your user-level `advisorModel`, it must be `claude-fable-5-2` (see the [Advisor Checkpoints SOP](Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § Advisor-model pairing). To go back to `claude-opus-5-5` at `effort: xhigh` for @{SeniorAdviser}, change the `model:` pin and set `effort:` from `high` to `xhigh` in `.claude/agents/senior-adviser.md`, and in `Vault/Scripts/validate.sh` set `FABLE_PIN_COUNT=0`, `OPUS55_PIN_COUNT=28`, `XHIGH_EFFORT_COUNT=1` and `HIGH_EFFORT_COUNT=7` so Check 10 accepts the change. This edit is local-only too, per the note above: the pre-commit hook blocks committing it, so it stays an uncommitted change, and the daily pull skips and `/update` stops until you stash it. Run `git stash`, then `/update`, then `git stash pop`; the pop conflicts whenever the template has changed those lines.
- A POSIX shell and `bash`. On Windows this means Git Bash, which ships with Git for Windows. The vault's hooks are bash scripts, and `.claude/settings.json` invokes them through a shell expression that needs a POSIX shell to evaluate before it needs `bash` itself.
- `jq`. Required by the vault's hooks and the validator, including the hook that runs first-time setup. Without it, auto-onboarding is skipped and `Vault/Memory/onboarding-errors.md` records why.
- `git`. For cloning the repo, the pull-only update flow, and the commit hooks.
- No external API keys required for basic use
- Optional: HyperFrames video rendering (Nova's programmatic motion-graphics lane) needs Node.js 22+ and FFmpeg — all other work runs without them
- Be aware: once a day at most, and only when the vault is already on `local/main` with a clean working tree (plus a few narrower preconditions — see [SETUP.md § Accepted risk](Resources/Onboarding/SETUP.md)), a SessionStart hook fast-forwards `main` from the template repo and rebases your `local/main` on top; otherwise that pull skips and tries again next day. A conflicting rebase is cancelled automatically and `main` is reset back to before the run; run `/update` to resolve it interactively. If that automatic recovery itself fails, a `RECOVERY FAILED` line is reported in the session context.
- Be aware: a Stop hook saves every turn (your prompt and the reply, in full) as plain text under `Vault/Logs/Sessions/Captures/`. The folder is git-ignored, but it syncs to Google Drive when the vault lives there. `/recall` searches these files. Common secret formats are masked before a turn is written; the masking works by pattern and misses unusual formats, so do not paste passwords or keys into a prompt. Captures older than 90 days are deleted automatically when a new session starts, and you can delete any of them sooner. The hook has no off switch. Separately, Claude Code keeps its own transcript of each session in your home folder, by default under `~/.claude/projects/`. Those transcripts are not masked, and they sit outside the vault, so they do not sync to Google Drive with it and the 90-day limit above does not apply to them. This vault sets `cleanupPeriodDays` to 365 in `.claude/settings.json`, a one-year retention period in place of Claude Code's default 30 days; sessions started or last continued in Claude Desktop or Cowork are kept past that by default. You can delete any transcript by hand sooner.

These are the dependencies the vault's scripts actually use, confirmed by reading the scripts themselves; the install path has not yet been exercised on a machine that genuinely lacks any of them, so treat that case as untested rather than assumed to fail.

---

## Repo layout

```
Claude - TEMPLATE/
├── .claude/
│   ├── agents/                        ← persona files for all 28 team members
│   ├── commands/                      ← slash commands (/onboard, /update, /hire, /handoff-save, /handoff-load, …)
│   ├── hooks/                         ← SessionStart / UserPromptSubmit bash hooks
│   ├── output-styles/                 ← reply styles (ELI5, ASD-STE100); switch with /output-style
│   ├── skills/                        ← 35 reusable skill modules (see its README.md)
│   └── settings.json                  ← permissions, hooks, enabledPlugins
├── Chats/                             ← per-conversation workspaces, created via /chat (git-ignored)
├── Inbox/                             ← Personal/ and Team/ scratch, staging for unrouted material (git-ignored)
├── Projects/
│   ├── YYYY-MM-DD-<name>/             ← one folder per piece of work; CONTEXT.md + HISTORY.md travel with it
│   └── Template/                      ← blank project scaffold (copy when starting new work)
├── Resources/
│   ├── Assets/                        ← shared images and demo assets
│   ├── Build Standards/               ← extracted technical build standards
│   ├── Git/                           ← cloned reference repos (git-ignored)
│   ├── Refs/                          ← indexed documentation references (INDEX.md + IMPORT.md)
│   ├── Learn/                         ← interactive onboarding guide (index.html)
│   ├── Onboarding/                    ← SETUP.md, team-onboarding-guide.md, dependencies.md, …
│   │   └── Demos/                     ← 5 sample onboarding projects
│   ├── Platform Specs/                ← platform ad-spec references (currently Meta ads)
│   ├── Research/                      ← Senior Researcher's role research briefs
│   └── SOPs/                          ← Advisor Checkpoints, Repo Consultation, etc.
├── Vault/                             ← persistent internal storage (full map: Vault/README.md)
│   ├── Archive/                       ← retired projects and personas
│   ├── Learning/                      ← personal /teach workspaces (git-ignored)
│   ├── Logs/                          ← session captures and handoffs (git-ignored), clone and import failure logs
│   ├── Memory/                        ← persistent session memory
│   ├── Plans/                         ← /improve audit plans (git-ignored)
│   └── Scripts/                       ← validate.sh — the consistency checker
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

Issues and PRs welcome. If you build a new persona, SOP, or skill worth sharing — open a PR with a brief description of what it covers and why.
