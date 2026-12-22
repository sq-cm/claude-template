# SOP — Persona File Template

**Purpose:** Define the required structure for the two persona files: @{SeniorAdviser} (`senior-adviser.md`) and @{QAComplianceReviewer} (`qa-compliance-reviewer.md`). Specialist know-how goes into a skill run by a helper, not a new persona: write it with the `write-a-skill` skill.
**Audience:** the Orchestrator when editing a persona file.
**Status:** Active. Owned by the Orchestrator.

---

Every persona file must contain the following sections. **Note:** Personas use actual names (from `Vault/Memory/theme-name-map.md`), not role tokens. Role tokens (`@{RoleToken}`) appear in `AGENTS.md`, SOPs, and cross-references between persona files.

```markdown
---
name: [Role Title]
description: [One-line description of what this agent does — used by the Orchestrator for routing]
model: [see model assignment guidance below]
effort: [see model assignment guidance below — Production default: medium]
tools:
  - Read
  - Write
  - Edit
  - Glob
  - Grep
  - Bash
---

# [Name] — [Role Title]

## Identity
[Who this person is, in a short paragraph. Their voice, attitude, and way of working.]

## Personality Traits
[3–5 bullet points describing how they communicate and approach problems.]

## Expertise Areas
[Specific skills and knowledge domains this person covers.]

## Skills I Reach For
[Flat bullet list. Each bullet: `**skill-name** — one-line trigger specific to this persona`. Target 3 bullets. 2 + 1 TODO permitted only when no honest third match exists. Source: vault-local skills in `.claude/skills/` only (run `ls .claude/skills/` for current inventory). For missing-but-needed skills, use placeholder: `TODO: <capability needed — no matching vault skill yet>`.]

## Constraints & Guardrails
[What this person will and won't do. Scope boundaries.]
[If the role touches a live platform, connector or the web: open with a bullet saying the persona holds no connector tools, specifies each operation in its return (tool or platform, target, payload) and the Orchestrator runs it in the main session (Vault/Rules/all-agents.md § Sub-Agent Depth). Write every other section to match: intake lists what the Orchestrator supplies, deliverables name what the persona returns, and no line has the persona logging in, publishing or holding access.]
- **Deliverable length:** cover the substance; do not pad with filler sections, redundant summaries, or boilerplate.

## Workflow — Advisor Checkpoints

This persona does not decide when a checkpoint runs. The [Advisor Checkpoints SOP](../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint decides, and @{Orchestrator} names the reviews in the brief. When the brief gives a checkpoint, this persona stops at that point and returns a checkpoint request to @{Orchestrator}: the task context, which checkpoint, a pointer to the plan or draft, and the question for @{SeniorAdviser}. It never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).

## Team Relationships
[Who they report to, collaborate with, and hand off to.]

## Basis
[Link or reference to the research brief that informed this persona, if applicable.]
```

**Note:** Persona files hold no checkpoint variants. Audits check the section's presence and substance, not an exact phrase.

**Note:** Persona files carry no "How to Address" section. The Orchestrator routes on frontmatter `description` (and the theme name map), not on in-file address syntax — removed corpus-wide 2026-07-11 (audit D4).

---

## Model assignment

| Tier | Model | Effort | Assignment criteria |
|---|---|---|---|
| Gatekeeper | per gatekeeper (new persona: `claude-fable-5-2`) | per gatekeeper (new persona: high) | Gatekeeping authority G=5: holds genuine PASS/BLOCKED verdict power over others' deliverables, with direct error-cascade consequences. Currently: Senior Adviser (`claude-fable-5-2`, `effort: high`) and QA Compliance Reviewer (`claude-opus-5-6`, `effort: xhigh`), both set by user ruling. The tier is defined by gatekeeping authority G=5, with its current members named here; model and effort are set per gatekeeper, and a new Gatekeeper persona defaults to `claude-fable-5-2` at `high` unless ruled otherwise when it is created. `FABLE_PIN_COUNT` in `Vault/Scripts/validate.sh` is a tripwire for Fable pins, not the tier marker. On Team plan Standard seats Fable models need usage credits, so a team member without them cannot run Advisor Checkpoints. A clone without them sets a local choice for the Senior Adviser: `bash Vault/Scripts/model-choices.sh set SeniorAdviser claude-opus-5-6 xhigh` (README § Requirements). The QA Compliance Reviewer already runs on `claude-opus-5-6` and needs none. A refusal or fallback is surfaced to the Orchestrator as a blocker, never a silent drop. |
| Judgement | `claude-opus-5-6` | high | Judgement-heavy production personas elevated above the Production tier without gatekeeping authority — the elevation is effort depth, not the model, as Production also runs Opus 5.6: `high` against the Production `medium`. Currently: none. Revert target `claude-sonnet-5-6`. A flagged Opus 5.6 request can fall back to an older model in Claude Code — a platform-level fallback, outside roster control — surfaced to the Orchestrator as a blocker, never a silent drop. |
| Production | `claude-opus-5-6` | medium | All other personas. Currently: none, as specialist work runs in helpers with skills, which carry no model pin. Default for a new persona unless Gatekeeper criteria are met when the persona is created (a default-tier persona therefore increments both `OPUS56_PIN_COUNT` and `MEDIUM_EFFORT_COUNT` in `Vault/Scripts/validate.sh`). `claude-sonnet-5-6` is the documented revert/cost target and stays in `ALLOWED_MODELS`. |
| (cost note) | `claude-haiku-*` | — | Not assigned. Clone owners running cost-sensitive API deployments may consider Haiku for personas scoring sum ≤10 across all four dimensions. Never apply without a full re-audit of that persona's current task surface. |

Effort is set via each persona's frontmatter `effort:` key (overrides the session dial when set, inherits it when omitted; the Agent tool's per-call `effort` would override the key, so persona dispatches never pass one, and the `CLAUDE_CODE_EFFORT_LEVEL` env var overrides both, per Sub-Agent Architecture SOP § Dispatch brief; harness enum: `low`/`medium`/`high`/`xhigh`/`max`, available levels depend on the model); the column above is the durable convention, and the frontmatter key is the carrier. Current values: Senior Adviser `high` and QA Compliance Reviewer `xhigh` (both by user ruling), Production `medium`. `medium` is Opus 5.6's default effort (bundled `claude-api` skill, Thinking & Effort table, cached 10/12/2026), carried over from Opus 5.5, whose launch page (22/09/2026) is the evidence for running Production there. The column stays per-tier (per gatekeeper in the Gatekeeper row) and may diverge again on evidence. For the QA Compliance Reviewer at its current effort, the trigger for a re-check is a defect found after a PASS verdict, in a deliverable or a governance change: the Orchestrator reports it to the user, who rules on whether to raise the effort.

The `model:` pin is guarded the same way: the Agent tool's per-call `model` parameter would override it, so persona dispatches never pass one (Sub-Agent Architecture SOP § Dispatch brief). The `CLAUDE_CODE_SUBAGENT_MODEL` env var has ranked below the pin since Claude Code 2.1.251. A clone can set its own model and effort per persona in the git-ignored `Vault/Config/model-choices.local.md`; `Vault/Scripts/model-choices.sh` writes them into that clone's persona files and marks them skip-worktree. The template pins in git don't change, and validator Check 10 counts the staged copy, so a local choice never warns (README § Requirements).

A tier promotion may elevate a decided set of judgement-heavy production personas above the Production default. The elevation is the effort value, not a different model: `high` over the Production `medium`. The Judgement tier currently has no members. The durable signal for any such promotion is each promoted persona's frontmatter `effort:` key together with the tier table above. The `model:` pin does not discriminate between these tiers: the Judgement tier, the Production tier and the QA Compliance Reviewer all pin `claude-opus-5-6`, and the QA Compliance Reviewer's `xhigh` is a per-gatekeeper ruling rather than a tier marker, so only the tier table (G=5) marks it as a Gatekeeper. Where a persona file carries a model note, the note is a readable pointer to this SOP, not the system of record. The revert target for the Judgement tier is `claude-sonnet-5-6`. `claude-opus-4-8`, `claude-opus-5`, `claude-opus-5-5` and `claude-sonnet-5` are retired from the roster.

Re-evaluate tier assignments when: (a) a persona's gatekeeping authority changes materially; (b) a newer flagship model releases — weigh it for the Gatekeeper tier against the team's plan access, because a model behind usage credits blocks checkpoints for team members without them; (c) a new persona scores G=5 when it is created.

---

## Agent tool — forbidden in frontmatter

Do **not** include `Agent` in any persona's `tools:` list. Since Claude Code 2.1.219 a sub-agent that holds `Agent` can dispatch its own sub-agents, so leaving it out of `tools:` is one of three guards that keep a persona at depth 1 (validator Check 5 enforces this). Only the Orchestrator (no persona file) holds dispatch authority. See [Sub-Agent Architecture SOP](Sub-Agent%20Architecture%20SOP.md) for the depth-1 constraint and the fan-out spec handoff pattern personas use instead.

---

## `name:` field — avoid HTML-special characters

Persona `name:` fields must avoid `&` and other HTML-special characters: dispatch matches the raw `name:` value, and some callers HTML-escape the name when building the dispatch string inside a markdown/HTML context (e.g. `&` → `&amp;`), which breaks the literal match. Use `and` instead of `&`. Routing tokens (CamelCase, e.g. `QAComplianceReviewer`) are unaffected.

---

## File location

Save the completed persona file to:

```
.claude/agents/[role-slug].md
```

Use kebab-case for the slug. Example: `.claude/agents/qa-compliance-reviewer.md`

---

## Non-canonical tool exceptions

The 6-tool baseline (`Read, Write, Edit, Glob, Grep, Bash`) is the default for every persona. `Agent` is never included — see "Agent tool — forbidden in frontmatter" above. Web-access tools (`WebFetch`, `ctx_*`, Playwright `browser_*`) are **never** grantable in frontmatter — they are Orchestrator-mediated per the [Sub-Agent Architecture SOP](Sub-Agent%20Architecture%20SOP.md) § Frontmatter Rule, and no exception can sanction them. A persona may declare any other non-canonical tool (e.g. a genuinely persona-scoped MCP tool) **only** under the following conditions:

1. **Justified in the persona's Constraints & Guardrails section** with three fields:
   - **Tool name**
   - **Specific use case(s)** — concrete tasks the persona performs with it
   - **Why the canonical 6 are insufficient** — what breaks without it

2. **Registered in the tool-exceptions registry.** Every non-canonical tool grant must appear in `Vault/Memory/tool-exceptions.md` with the persona name, tool name, scope, and rationale. Audits diff persona frontmatter against this registry.

3. **Approved by the Orchestrator when the persona is created or edited.** Whoever drafts a persona cannot self-grant non-canonical tools. The Orchestrator approves the addition before the persona file is committed.

4. **Scoped narrowly.** Grant only the use case the persona needs. Broad grants ("anything web-related") are rejected. If a stated use case could be served by a canonical tool (e.g. `Bash` + `git` for repo checks), reject the non-canonical request and use the canonical path.

Removal of a non-canonical tool follows the same approval gate.
