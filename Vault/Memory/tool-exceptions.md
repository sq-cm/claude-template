---
name: tool-exceptions
description: Registry of personas holding non-canonical tools (outside the 6-tool baseline). Audits diff persona frontmatter against this file.
metadata:
  type: reference
---

# Tool Exceptions Registry

Canonical baseline (Persona Template SOP): `Read, Write, Edit, Glob, Grep, Bash`. `Agent` (and its old name `Task`) is forbidden in persona frontmatter in any form, including `Agent(…)` — see [Sub-Agent Architecture SOP](../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md).

Any persona frontmatter declaring a tool outside the baseline must be listed here, with the Orchestrator's approval recorded. Removal follows the same gate.

## Active exceptions

> **Intentionally empty.** No persona currently exceeds the 6-tool canonical baseline (`Read, Write, Edit, Glob, Grep, Bash`). This empty state is by design, not an un-run audit — a diff-audit finding the table empty should treat it as "no active exceptions to register," not "audit found nothing." The two former entries (Casey/`WebFetch`, Lex/`WebFetch`) were removed on 2026-06-19 (plan 004) and recorded in the Removed / historical section below.

Each row's Persona cell includes the persona's file stem in backticks, e.g. Quinn (QA Compliance Reviewer, `qa-compliance-reviewer`), and the Tool cell names the tool in backticks; `validate.sh` Check 5 matches the stem and the tool, and ignores the Removed table.

| Persona | Tool | Scope | Rationale | Approved | Approver |
|---|---|---|---|---|---|
| _(none)_ | | | | | |

## Removed / historical exceptions

| Persona | Tool | Scope (when active) | Reason removed | Removed | Plan |
|---|---|---|---|---|---|
| Casey (Webflow Developer) | `WebFetch` | `link-checker` skill only — crawling static + CMS links for broken/insecure/redirect detection. Not for general web browsing, not for skills-repo update checks (used `Bash` + `git` against `Resources/Git/` clones for those). | `context-mode` hard-blocks `WebFetch` for sub-agents with no opt-out; Casey runs only as a sub-agent, so the grant was impossible to use at runtime. Live link-crawl is now routed via the Orchestrator pre-fetch pattern (`ctx_fetch_and_index` at top level, crawl results passed into Casey's prompt). | 2026-06-19 | 004 |
| Lex (Legal and Compliance Writer) | `WebFetch` | Read-only statute/regulator-source lookups against a fixed 10-domain allowlist only (oaic.gov.au, legislation.gov.au, accc.gov.au, acma.gov.au, ftc.gov, cppa.ca.gov, congress.gov, edpb.europa.eu, eur-lex.europa.eu, ico.org.uk). No form submission, no fetch outside the list; flag-and-stop if a source unreachable. | `context-mode` hard-blocks `WebFetch` for sub-agents with no opt-out; Lex runs only as a sub-agent, so the grant was impossible to use at runtime. Currency-of-law retrieval is now routed via the Orchestrator pre-fetch pattern (`ctx_fetch_and_index` against the allowlist at top level, excerpts passed into Lex's prompt); the CURRENCY WARNING fallback fires when no excerpt block is present. | 2026-06-19 | 004 |

> **Annotation (2026-07-01) — rationale corrected; the removals still stand.** The "Reason removed" cells above cite a runtime-impossibility claim (`context-mode` "hard-blocks `WebFetch` for sub-agents with no opt-out… impossible to use at runtime") that empirical re-verification on 2026-07-01 found false: the tools are technically reachable from a dispatched sub-agent. Both removals still stand and remain correct — Casey and Lex hold no exception — but on the corrected basis: self-service fetch/browse by a persona is **prohibited by policy and actively policed by the environment**, not technically impossible. Live fetch is the Orchestrator's job (main-session pre-fetch, results passed into the persona's prompt). See [Sub-Agent Runs and Permissions SOP](../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § "Web Fetch & Visual Eval for Sub-Agents".

> **Annotation (2026-08-06) — main-session WebFetch interception under context-mode re-verified.** Re-verified WebFetch inertness under context-mode. Two runs (main Orchestrator session post-`/clear`, context-mode active; second run in a fresh session per Checkpoint A's clean-session precondition): `WebFetch(url: "https://code.claude.com/docs/", prompt: "Return the page title only.")` returned an error before any permission prompt or network fetch, identical both times: `context-mode: WebFetch redirected. Call mcp__plugin_context-mode_context-mode__ctx_fetch_and_index(url: "https://code.claude.com/docs/", source: "...") to fetch + index the page, then mcp__plugin_context-mode_context-mode__ctx_search(queries: [...]) ... Both have full network access. Retry the same call on a transient DNS error (EAI_AGAIN, ETIMEDOUT, ENETUNREACH).` WebFetch never executed; the context-mode PreToolUse hook redirected before any network call. Classification: Branch 1 — intercepted; the inertness claim is true while the plugin is active, and interception is deterministic, not context-dependent. Consistent with prior test RV3 (2026-07-29 audit). (Moved word for word from the change log of the Sub-Agent Architecture SOP when that section was removed on 17/12/2026.)

## How to add an entry

1. Persona's Constraints & Guardrails section must declare the three required fields (tool name, use case, why canonical insufficient) — see `Resources/SOPs/Persona Template SOP.md` § Non-canonical tool exceptions.
2. Orchestrator approves when a persona is created or edited.
3. Append row to the Active exceptions table above with date and approver. The Persona cell carries the file stem in backticks and the Tool cell the tool in backticks, or `validate.sh` Check 5 fails.
4. Persona frontmatter `tools:` list updated to include the granted tool.

## How to remove an entry

1. Orchestrator approves removal.
2. Persona frontmatter updated to remove tool.
3. Persona Constraints section updated to remove the exception block.
4. Row moved from Active to Removed/historical with date and reason.

## Sub-baseline grants

Narrowings **below** the 6-tool baseline are recorded here for the same audit purpose — a diff of persona frontmatter against the baseline also surfaces missing tools, and this table says which gaps are deliberate.

| Persona | Granted tools | Removed from baseline | Rationale | Date | Plan |
|---|---|---|---|---|---|
| Odin (Senior Adviser) | `Read, Glob, Grep` | `Write, Edit, Bash` | Advice-only role — persona (:59 "No execution") and Advisor Checkpoints SOP state Odin never writes files, runs tools, or produces deliverables; the full grant was a false capability contract (audit C4). | 2026-07-11 | phase-4-personas |
| Quinn (QA Compliance Reviewer, `qa-compliance-reviewer`) | `Read, Write, Glob, Grep, Bash` | `Edit` | She writes a new QA record for each review and never revises a deliverable, so Edit had no use. | 2026-12-21 | open-items-6-9 |
