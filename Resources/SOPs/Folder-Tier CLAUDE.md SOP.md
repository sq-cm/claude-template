# SOP — Folder-Tier CLAUDE.md

**Purpose:** Define when a rule belongs in a folder-level `AGENTS.md` rather than the root file, how these files load, and how they're governed.
**Audience:** The Orchestrator (owns all folder-tier files), all working personas (read-path recipients).
**Status:** Active. Owned by the Orchestrator.

---

## Purpose

A folder-tier `AGENTS.md` is a lazy-loaded enforcement backstop scoped to one folder. It costs nothing in a session that never touches the folder, and attaches automatically the moment a file inside it is read — no manual lookup, no reliance on memory.

## Placement test

Ask where the rule is true, then place it at the narrowest tier that still covers every case:

- True everywhere → user-level `CLAUDE.md` (`~/.claude/CLAUDE.md`)
- True for this project, not universally → `Vault/Rules/all-agents.md` if any persona or sub-agent needs it; root `AGENTS.md` only if it binds the main session alone (§ Root exception)
- True for one folder only → folder-tier `AGENTS.md` in that folder

## Load semantics

Empirically verified 06/07/2026, the `.claude/` result re-tested 29/07/2026 and 06/09/2026 (findings summarised in full below):

- **Not injected at session start.** Zero per-session cost while the folder is untouched.
- **Injected on Read.** The first Read of any file in the folder attaches the folder's `CLAUDE.md` (now a stub whose `@AGENTS.md` import carries the content) to that tool result — in the main session and identically for a dispatched sub-agent on its own Read.
- **Write of a new file and Edit do not trigger injection directly.** But Edit requires a prior Read in the same conversation, and that Read fires the injection — so the normal edit path is still covered.
- **`.claude/` injects.** A 06/07/2026 test (two separate Reads of files in `.claude/agents/` in one session) recorded no injection; live tests on 29/07/2026 (main session plus two sub-agents) and on 06/09/2026 (clean session, first Read of `.claude/agents/senior-adviser.md`, Claude Code 2.1.263) each attached `.claude/agents/CLAUDE.md` to the tool result. The 06/07 result is superseded; its cause was not recorded (harness versions were not captured then) and is most likely a harness change, not a folder property. Confirmed for `.claude/`; other dotfolders are untested.

**Consequence:** folder-tier files are read-path backstops. A rule that gates a decision made *before* the folder is touched (routing, QA Gate trigger, Fast-Path eligibility) or that must hold on a blind write-only path stays at the root: `Vault/Rules/all-agents.md` when personas need it, root `AGENTS.md` when only the main session does. Folder-tier files carry rules the acting persona needs at the point they're already looking at a file in that folder.

## Canonical list

Each folder below carries an `AGENTS.md` (the content) plus a one-line `CLAUDE.md` stub (`@AGENTS.md`). The stub exists because Claude Code reads `AGENTS.md` only when no `CLAUDE.md` exists, and not at all on older versions or some setups. The one exception is `.claude/agents/`, which keeps a full `CLAUDE.md` and no `AGENTS.md`, because only Claude reads that folder.

**Root exception (plan 228).** The root `CLAUDE.md` is `@Vault/Rules/all-agents.md`, not `@AGENTS.md`. `CLAUDE.md` loads natively into every session, sub-agents included, so it carries only the rules every agent needs. The root `AGENTS.md` holds the Orchestrator-only rules and nothing imports it: the SessionStart hook `.claude/hooks/load-orchestrator-rules.sh` prints it to the main session only (sub-agents don't fire SessionStart), and re-prints it after `/compact`, resume and clear. This keeps about 7k characters of routing rules out of every sub-agent's context. `Vault/Scripts/validate.sh` Check 21 enforces the root stub, and a size check holds root `AGENTS.md` to 9,000 characters, under the hook output cap. Folder-tier pairs are unchanged.

Folders shipping a folder-tier file today:

- `Resources/SOPs/`
- `.claude/agents/` — full `CLAUDE.md`, no stub (see above); **loads on Read** like the others (§ Load semantics carries the superseded 06/07 no-injection record). It restates persona-governance rules whose authoritative sources are root `AGENTS.md` and the Persona Template SOP.
- `Vault/Memory/`
- `03 Deliverables/` in every project folder (ships with `Projects/Template/`)

## Governance

Folder-tier `AGENTS.md` and `CLAUDE.md` files are **Orchestrator-only edit surfaces**, identical protection to root `AGENTS.md`. No persona edits one directly — a persona that spots a needed change surfaces it to @{Orchestrator}.

## Content rules

- Keep each file to roughly **15 lines**.
- Every folder file cites its authoritative SOP or reference — it points, it doesn't duplicate. No repeated numbers, thresholds, or procedures; if the source changes, the folder file shouldn't need a matching edit.
- Drift check = pointer validity (does the citation still resolve, does it still say what the folder file implies). Performed during the recurring audit in [Context Overhead Audit SOP.md](Context%20Overhead%20Audit%20SOP.md).
- `Vault/Memory/AGENTS.md` stays especially minimal — that folder is read on nearly every session, so its per-touch cost matters more than most.

## QA carve-out

The `AGENTS.md` and its `CLAUDE.md` stub inside `03 Deliverables/` are folder infrastructure, not deliverables. They are exempt from the QA Gate and from the general rule that files in `03 Deliverables/` are QA-passed — see [QA Gate SOP.md](QA%20Gate%20SOP.md) § When the QA Gate runs.
