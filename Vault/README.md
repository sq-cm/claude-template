# Vault

Persistent internal storage for the studio. Everything in `Vault/` is durable and outlives any single session.

## Subfolder map

| Subfolder      | Purpose                                                                                  |
| -------------- | ---------------------------------------------------------------------------------------- |
| `Memory/`      | Orchestrator's persistent memory store. See `Vault/Rules/all-agents.md` § Memory for the two-stage write protocol. |
| `Memory/Sessions/` | Per-clone, gitignored. Stage-1 destination for new memories — pending `/memory-reconcile`. |
| `Memory/Notes/<YYYY-MM>/` | Per-clone, gitignored (skeleton kept via `.gitkeep`). Stage-2 destination after reconcile; `context.md` points here. |
| `Rules/`       | `all-agents.md`: rules for every agent (main session and sub-agents), loaded by the root `CLAUDE.md`. Governance artefact: Orchestrator-only edits, prompts before any edit. |
| `Config/`      | Per-clone persona model and effort choices, in `model-choices.local.md`. Written by `Vault/Scripts/model-choices.sh` (`set` records a choice and creates the folder on first use; `apply` writes the choices into the persona files). Git-ignored, with nothing tracked, so a fresh clone has no `Config/` until the first `set`. |
| `Learning/`    | Personal `/teach` workspaces, one subfolder per topic. Git-ignored except `README.md` (data is personal, Drive-backed, never pushed). |
| `Archive/`     | Retired projects, personas, briefs, artefacts. Preserves original folder structure.      |
| `Logs/`        | Append-only operational logs. `Sessions/Captures/` holds the plain-text copy of every turn that the `capture-log.sh` Stop hook writes (git-ignored, with best-effort cleanup: when a new session saves its first turn, the hook deletes whole files last modified more than 90 days ago, and a resumed session updates its file's last-modified date (not the date in its name), so old turns can stay longer than 90 days); `Handoffs/` holds `/handoff-save` briefs (git-ignored); `.soft-limit/` holds the soft-limit hooks' per-session flags (git-ignored); `problems.md` holds one line per problem an unattended session hit (git-ignored); `CHANGELOG-Archive.md` holds the older months of the root `CHANGELOG.md` (tracked). |
| `Plans/`       | Output home for `improve`, advisor plans, and `writing-plans` artefacts. Git-ignored (per-clone working plans, never Deliverables). |
| `Specs/`       | Output home for `brainstorming` design specs. Git-ignored.                               |
| `Queues/`      | Session queue files written by `/queue`, one per run (`<YYYY-MM-DD>-<slug>.md`). Git-ignored; each is deleted when its queue is empty. |
| `Scripts/`     | Vault-local automation scripts (e.g. theme sync).                                        |

## Rules

- All persistent memory writes go to `Vault/Memory/` — not the Claude Code default internal path.
- New subfolder creation belongs to the Orchestrator. Working personas surface the need; they do not create the folder.
- Effort dial (operator mechanics, referenced from AGENTS.md § Default Mode): set via `/model` or `--effort` for the main session — the session dial reaches only sub-agents with no `effort:` key, so never a persona; per-agent `effort:` frontmatter sets a persona's tier (tier defaults: Persona Template SOP § Model assignment). The Agent tool's per-call `effort` parameter overrides frontmatter, so persona dispatches never pass one; the `CLAUDE_CODE_EFFORT_LEVEL` env var overrides both. Neither `/model` nor the session dial changes a `model:` pin, but the per-call `model` parameter overrides one, so persona dispatches never pass that either (Sub-Agent Architecture SOP § Dispatch brief). Verified 07/08/2026; per-call override from the Claude Code 2.1.292 docs, 16/10/2026; session-dial reach and model order from the sub-agents docs, 16/10/2026.

## Root-level layout

Reference detail for Vault/Rules/all-agents.md § Vault Structure. The operative rules (root reserved for named folders, no new root folders, the dotfolder exemption, and the `.claude/`-write boundary) live in `Vault/Rules/all-agents.md`; the tables and rationale below are the lookup behind them.

### Permitted root-level folders

| Folder       | Purpose                                                     |
| ------------ | ----------------------------------------------------------- |
| `.claude/`   | Persona files (`agents/`), hooks/settings, skills, commands |
| `Workspace/` | `Projects/` holds client and campaign project folders; `Chats/` holds per-conversation folders (`[YYMMDD] [Chat Name]/`, created only via `/chat`); `Inbox/` holds your scratchpad and unrouted material. Any per-clone links to outside folders (made with `/link-folder`, git-ignored) sit beside them |
| `Resources/` | SOPs, repo clones, research briefs, build standards, onboarding, shared assets |
| `Vault/`     | Persistent internal storage — see the subfolder map above   |

### Permitted root-level files

Repo conventions, not storage folders:

| File | Purpose |
| ------------ | ----------------------------------------------------------- |
| `AGENTS.md` | Orchestrator rules, delivered to the main session only by the `load-orchestrator-rules.sh` SessionStart hook (≤ 9,000 characters) |
| `CLAUDE.md` | One-line stub (`@Vault/Rules/all-agents.md`) so every agent loads the shared rules |
| `README.md` | Human-readable repo overview |
| `CHANGELOG.md` | Append-only log of shipped changes; upgrade reference for clones |
| `install.sh` | Installer script (bash) for new team members |
| `install.bat` | Installer script (Windows) for new team members |
| `.env` | API keys and secrets (git-ignored) |
| `.env.example` | Template for `.env` — safe to commit |
| `.mcp.json` | Project MCP server settings (git-ignored, may hold secrets). Optional; made by copying `.mcp.json.example` |
| `.mcp.json.example` | Template for `.mcp.json` — safe to commit. Ships with an empty `mcpServers` block |

API keys and secrets live in `.env` at the vault root (git-ignored). Copy `.env.example` to `.env` before first use.

### Tool/VCS dotfolder carve-out

Dotfolders managed by external tooling (`.git/`, `.githooks/`, `.obsidian/`, `.vscode/`, `.claude/`) are exempt from the no-new-root-folders rule. Dotfiles such as `.gitignore` and `.gitattributes` are likewise exempt from the permitted-files table — repo conventions only. (`.env`, `.env.example`, `.mcp.json` and `.mcp.json.example` appear in the file table for clarity since they carry vault-level secrets policy.)

### `.claude/` write-permission rationale

There is deliberately no `Write(.claude/**)` / `Edit(.claude/**)` auto-approve grant in `.claude/settings.json` — and such a grant would be inert. Claude Code treats `.claude/` writes as protected-path writes and checks them *before* any allow rule from a settings file: they are never auto-approved — they prompt for confirmation or are routed to the auto-mode classifier, and in `dontAsk` mode they are denied (Claude Code permission-modes docs § Protected paths, checked 04/09/2026). The absence of the grant is therefore a statement of intent, not the enforcing mechanism — the enforcement is Claude Code's own. The intent stands: changes to the rules the team runs on should be a deliberate, surfaced act. Do not add the grant without a maintainer decision to do so.
