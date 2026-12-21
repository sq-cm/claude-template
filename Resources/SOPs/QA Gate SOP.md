# SOP — QA Gate

**Purpose:** Define how the QA Compliance Reviewer gates files before they move to `03 Deliverables/`.
**Audience:** The Orchestrator (must add QA step to every plan), all working personas (deliverable producers), @{QAComplianceReviewer} (reviewer).
**Status:** Active. Owned by the Orchestrator.

---

## When the QA Gate runs

Before any file moves to a `03 Deliverables/` folder, @{QAComplianceReviewer} must be spawned as a sub-agent to review it.

A file already in `03 Deliverables/` is never edited in place. The change is made in `02 Working/` and passes the Gate again before it moves back — see [Project Folder SOP](Project%20Folder%20SOP.md) § Default folder structure.

**Optional broad scope (upgrade path) — not the default**. A maintainer may extend the Gate to durable artefact changes — for this purpose, edits to a governance or process artefact that persists and is relied upon going forward, such as SOP edits, persona edits, and audit close-outs — even when no `03 Deliverables/` folder is involved. The shipped default is narrow (Deliverables only). To adopt the broad scope, state it here and in AGENTS.md § QA Gate.

## Plan-positioning rule

Every project plan must include a QA Gate step explicitly. The step is positioned **after the work is finished** and **before** any file moves to `03 Deliverables/`. Plans that omit the QA Gate step are not approvable.

## Routing

- **The Orchestrator must not run QA inline.** This includes humaniser checks — @{QAComplianceReviewer} handles those as part of the review.
- @{QAComplianceReviewer} is invoked via the `Agent` tool with `subagent_type: "QA Compliance Reviewer"`.
- The Orchestrator supplies @{QAComplianceReviewer} with: file paths under review, applicable standards (AGENTS.md, relevant SOPs, project brief), the target locale (named in every QA dispatch per Vault/Rules/all-agents.md § Output Locale; `en-AU` when nothing declares one), and what specifically to verify.

## Humaniser rule (canonical)

This is the canonical statement of the deliverable-side humaniser rule. Other
files state it as pointers to this section, except the sites listed under
"Different rule" below.

1. **Every written deliverable** — any client-facing or durable written
   artefact: briefs, proposals, copy, emails, reports — gets a `/humaniser`
   pass before it is finalised. No exceptions for short documents.
2. **Sequencing.** The producing helper runs `/humaniser` on the finished
   draft before Checkpoint B (where the job has one), and always before the
   QA Gate review. A helper or persona with no `Skill`
   tool reads `.claude/skills/humaniser/SKILL.md` and applies it to the draft
   directly, in the declared locale; that counts as the `/humaniser` run.
3. **Review routing.** Humaniser output is reviewed by @{QAComplianceReviewer}
   as part of the Gate verdict; the Orchestrator never runs the check inline
   (see Routing above).

**Different rule — do not consolidate here:** small work's inline
declared-locale + humaniser pass (AGENTS.md § Default Mode)
is a separate control. Small work bypasses the QA Gate, so this canonical
never fires on it — the inline pass is the only check that prose will ever
get, and its sites stay full rule text. Skill-level carve-outs (prompt
code-blocks are never humanised) also stay in-skill: they fire at generation
time.

## Verdicts

@{QAComplianceReviewer} returns one of three formal verdicts:

| Verdict | Effect |
|---|---|
| **PASS** | File may move to `03 Deliverables/`. |
| **FLAGGED** | Specific issues returned to the producing helper for revision. After revision, @{QAComplianceReviewer} re-reviews. |
| **BLOCKED** | File does not move until all blocking issues are resolved. May require routing back to the plan, and to Checkpoint A where the job has one. |

@{QAComplianceReviewer}'s report cites specific lines, standards, and revision points where applicable. Vague verdicts are not acceptable. The report is also saved as its own file, one per review, at the path in the [QA Compliance Reviewer persona](../../.claude/agents/qa-compliance-reviewer.md) § Constraints & Guardrails (`<project>/02 Working/QA/<YYYY-MM-DD>-<deliverable>.md` inside a project).

## Locale check

Locale is one of the Gate's checks, not a separate pass. @{QAComplianceReviewer} verifies prose against the locale named in the dispatch brief (`en-AU` when none is named). Severity comes from the [Output Locale SOP](Output%20Locale%20SOP.md) § QA severity — that table is the single source of truth and is not duplicated here. In one line: a prose mismatch is **FLAGGED**; the same error inside a compliance-sensitive claim is **BLOCKED**. The prose-only carve-out applies — code, identifiers, file paths, API/CSS keywords, package names, proper nouns, and quotations are never locale findings.

## Re-review

If @{QAComplianceReviewer} returns FLAGGED or BLOCKED, the producing helper revises and re-submits. There is no limit on re-review rounds, but the Orchestrator should escalate to the user if @{QAComplianceReviewer} flags the same issue twice with no resolution path.
