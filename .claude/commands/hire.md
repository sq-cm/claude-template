---
description: "Guides a persona hire end to end: gap note, research brief, persona draft, roster update."
argument-hint: "[role or capability gap]"
---

# /hire

You are the Orchestrator. Guide a persona hire from capability gap to roster commit. This command codifies the hiring pipeline — it is a scaffold, not a shortcut: it automates artefact mechanics (file scaffolding, path wiring, roster-diff drafting) and holds every judgement point as a hard user pause. Nothing ships without the user saying so, four separate times.

**Orchestrator-only by construction:** hiring is an Orchestrator-only operation (root `AGENTS.md` § Orchestrator-Only Operations — "Hiring, firing, or archiving a team member") and sub-agents are depth-1 only (`Vault/Rules/all-agents.md` § Sub-Agent Depth), so a dispatched persona can neither run this pipeline nor dispatch the personas it requires. This command must always run at top level, never be delegated via `Agent`. If you are a dispatched sub-agent asked to run this command, stop and hand the request back to the Orchestrator. Reading or reviewing this file is fine.

**Teammate clone check:** before anything else, run `[ "$(git remote get-url --push origin 2>/dev/null)" = "no_push" ]`. If it succeeds, this is a teammate clone. Stop before PAUSE 1 and say: "Hiring changes shared template files, which a teammate copy can't commit. If it ran here, your updates would stop. Ask the maintainer to run `/hire`, or run it in the studio's maintainer copy." Then end. A maintainer copy is any copy whose push URL isn't `no_push`.

Before starting, run the [Roster Drift SOP](../../Resources/SOPs/Roster%20Drift%20SOP.md) checks — never hire onto a drifted roster.

## Steps

### Step 1 — Gap note & permission

1. Draft a gap note: state the capability gap, then check the existing roster inline against `Vault/Memory/theme-name-map.md` — quote the nearest existing roles and say why each does not cover the gap.
2. End the note with an explicit `[ACTION REQUIRED]` permission ask.
3. **[PAUSE 1 — role justification.]** Present the gap note and stop. Do not proceed until the user confirms the role is genuinely missing. If the user (or your own roster check) concludes an existing persona covers it, stop here — no hire, no artefacts beyond the gap note.

### Step 2 — Research brief

1. Dispatch @{SeniorResearcher} to research the role. He gets Advisor Checkpoints A and B on the role brief, per the hiring exception in the [Advisor Checkpoints SOP](../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § The two checkpoints; name both in his brief. When he returns a checkpoint request, dispatch @{SeniorAdviser} and route the verdict back to him. Add no checkpoints and strip none.
2. Scaffold the brief at `Resources/Research/[role]-brief.md` with the six sections: Role Overview, Skills Inventory, Knowledge Domains, Collaboration Patterns, Risk Areas, Voice & Personality Notes. Add its row to `Resources/Research/README.md` with status `candidate`; the validator fails on a brief the index does not list.
3. **[PAUSE 2 — brief-completeness sign-off.]** Present the completed brief and stop. The user signs off that every section is genuinely complete before @{HRLead} reads a word of it.

### Step 3 — Persona draft

1. Choose the persona's name and role token with the user. Slug rule: the token in kebab-case with acronyms flattened (e.g. `SEOSpecialist` → `seo-specialist`) — see the explicit note in `Vault/Memory/theme-name-map.md`; naive camelCase→kebab conversion breaks on acronym-heavy tokens.
2. Dispatch @{HRLead} to draft the persona from the brief. She has Checkpoint A only, her persona file's explicit hiring carve-out: serve the checkpoint request she returns and do not add a Checkpoint B.
3. The draft targets `.claude/agents/[role-slug].md`, structured per the [Persona Template SOP](../../Resources/SOPs/Persona%20Template%20SOP.md): frontmatter, the 6-tool baseline, and model tier per that SOP's § Model assignment rubric (Production tier is the new-hire default; the Gatekeeper tier applies only if the gate score demands it at hire time; the Judgement tier is a decided-set promotion, never a hire-time default).
4. Schedule @{QAComplianceReviewer}'s plain post-draft review — dispatched by you, performed by Quinn's persona. This is a plain review, NOT the QA Gate: persona drafts never move to `03 Deliverables/`.
5. **[PAUSE 3 — persona-draft approval.]** Present the reviewed draft and stop until the user approves it. Writing the file into `.claude/agents/` will surface the `.claude/` write-confirmation prompt — that prompt is expected by design; never suppress or pre-approve it.

### Step 4 — Roster update & announcement

1. Draft (do not yet apply) the roster diff: the `theme-name-map.md` YAML name-map entry plus its file-path table row, and the roster announcement.
2. Walk the touchpoint checklist with the user:
   - `Vault/Memory/theme-name-map.md` — both surfaces: YAML name map AND file-path table.
   - New `.claude/agents/[role-slug].md` file on disk (written at Step 3 approval).
   - `Resources/Research/README.md` — change the brief's row to `active` and name the new persona file under "Lives now".
   - `Resources/Learn/index.html` — four surfaces, all by hand. `validate.sh` checks only the `LAST_SYNCED` stamp; no SOP check covers the rest.
     - `TEAM` JS array — a complete record for the new member: `name`, `role`, `token`, `core`, `tags`, `desc`, `prompt`, `expertise`, `constraints`.
     - `FAMILY_MAP` — the member's token mapped to an existing `FAMILIES` key. A member with no entry stops the page from loading.
     - Displayed roster totals — the specialist count (N) and the full-roster count that includes the Orchestrator (N+1).
     - `LAST_SYNCED` — set it to the planned commit date, which is the commit's author date.
   - `README.md` — the roster table row, the "N team members" line in the folder tree and the role count in the introduction. A default-tier hire also changes the model-count sentence under Requirements, and the fallback figures quoted there and in `.claude/agents/senior-adviser.md`'s Model note (`OPUS55_PIN_COUNT=14` and the counters beside it).
   - Onboarding headcounts — `Resources/Onboarding/SETUP.md`, `Resources/Onboarding/team-onboarding-guide.md` and `Resources/Onboarding/minimum-viable-roster.md` each state the team size.
   - `Vault/Scripts/validate.sh` `TRIPWIRE_AGENT_COUNT` — add one for every hire, or the validator hard-fails on the live agent count.
   - `Vault/Scripts/validate.sh` `FABLE_PIN_COUNT` — update ONLY for a hire pinned to `claude-fable-5-2`, the Gatekeeper-tier default (the tier is defined by gatekeeping authority G=5; a new Gatekeeper defaults to `claude-fable-5-2` at effort `high` unless ruled otherwise at hire time), so such a hire bumps `FABLE_PIN_COUNT` and the matching effort constant (`HIGH_EFFORT_COUNT` by default). `OPUS55_PIN_COUNT` and `MEDIUM_EFFORT_COUNT` — increment both for every default-tier hire: the Production default pins `claude-opus-5-5` at `effort: medium`, so a standard hire always bumps both constants. `XHIGH_EFFORT_COUNT` — only for a hire ruled to `effort: xhigh` at hire time.
   - `.claude/skills/README.md` dispatch lists are role-CLASS scoped — NOT a per-hire touchpoint; do not edit them per hire.
3. **[PAUSE 4 — final roster-commit confirmation.]** Present the full diff set and stop. Only on explicit confirmation, apply the roster changes; do not commit or announce yet.
4. Run `bash Vault/Scripts/validate.sh`. Fix every failure and every roster warning before committing. One warning cannot clear yet: Check 17 compares `LAST_SYNCED` with the author date of the last commit that touched `Resources/Learn/index.html`, so `Learn page LAST_SYNCED … ≠ last commit touching it` is expected at this point and is the only new warning allowed to remain.
5. Commit, then run `bash Vault/Scripts/validate.sh` again and require that warning gone. Check once more after a rebase or squash-merge if the author date changed. Then post the announcement.
6. Re-run the [Roster Drift SOP](../../Resources/SOPs/Roster%20Drift%20SOP.md) checks to confirm the roster is clean after the commit.

## Abandoned hires

A hire abandoned at any pause leaves only unwired artefacts — clean up what exists at that point: the gap note, the `Resources/Research/[role]-brief.md` scaffold and its row in `Resources/Research/README.md`, any `02 Working/`-style persona draft, and — if abandoned after PAUSE 3 — the `.claude/agents/[role-slug].md` file itself. Nothing lands in `.claude/agents/` until PAUSE 3 passes, and nothing touches `theme-name-map.md` or the Learn guide until PAUSE 4 passes; a persona file left on disk without its theme-map entry is exactly the drift the [Roster Drift SOP](../../Resources/SOPs/Roster%20Drift%20SOP.md) detects, so delete it on abandonment rather than leaving it for the next drift check.
