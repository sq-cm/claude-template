# SOP — Advisor Checkpoints

**Purpose:** Define how and when the team consults the Senior Adviser during risky work.
**Audience:** Every working persona plus the Orchestrator at routing.
**Status:** Active. Owned by the Orchestrator.

---

## Why this exists

On risky work, having a stronger reviewer check the plan before substantive work and check the output before handoff catches structural mistakes cheaply — before they become files, embeds, or briefs that are hard to unwind.

This SOP is a Claude-Code-native adaptation of Anthropic's Advisor tool pattern. The native advisor server-tool ships in Claude Code — Claude consults a stronger model at decision points, governed by the `advisorModel` setting. We layer our own discipline on top: rather than leaving advisor calls to Claude's discretion, we spawn a strong-model subagent at *fixed* checkpoints. Same spirit: cheap executor for the bulk of work, strong reviewer at the moments that matter.

**Advisor-model pairing (load-bearing).** The platform requires the advisor to be **at least as capable as the request model** — peer is allowed, weaker is rejected, and a Fable request model accepts only a Fable advisor. @{SeniorAdviser} runs on `claude-fable-5-2` and @{QAComplianceReviewer} on `claude-opus-5-5`, both by user ruling. On Team plan Standard seats Fable models need usage credits. `advisorModel` is a user-level setting the repo cannot ship. Leaving it unset is valid; if it is set, it must be `claude-fable-5-2`, otherwise Senior Adviser dispatches fail with `cannot be used as an advisor when the request model is '<model>'`. When `advisorModel` is set to `claude-fable-5-2`, a QA Compliance Reviewer dispatch also carries a Fable advisor; whether that draws on Fable usage credits is untested as at 12/11/2026. Any clone that raises a gatekeeper above its `advisorModel` must raise `advisorModel` to match.

---

## Who is the Senior Adviser

The Senior Adviser is the team's advisor-only persona. They live at `.claude/agents/senior-adviser.md`. They may read and search files to check a claim, but never write or edit files or produce deliverables — they only return short enumerated advice when consulted (shape rules below).

The Senior Adviser is **not** directly addressable by the user. They are invoked only by **the Orchestrator**, via the `Agent` tool using the registered **Senior Adviser** agent type (which carries the model pin). Per the depth-1 sub-agent rule, consulting personas never invoke the tool themselves — they return a checkpoint request to the Orchestrator, which dispatches the Senior Adviser and routes the verdict back.

---

## When to run a checkpoint

This section **owns** the rule — edit it here only. Root `AGENTS.md` § Advisor Checkpoints, persona files and skills carry a pointer, not a second copy.

**A job gets at most two reviews.** Find its row:

| Job | Before the work | After the work |
|---|---|---|
| Not risky, not client work | none | none — normal testing and self-review |
| Risky, not client work | Checkpoint A | Checkpoint B |
| Client work, risky or not | Checkpoint A, only if risky | QA Gate only — no Checkpoint B |

**Client work** is anything headed for a project's `03 Deliverables/` folder ([QA Gate SOP](QA%20Gate%20SOP.md) § When the QA Gate runs).

A job is **risky** when it does any one of these:

1. **Creates, changes or removes a rule file or a guard.** Rule files are any `AGENTS.md` or `CLAUDE.md`, `Vault/Rules/all-agents.md`, an SOP, a persona file, a skill file, a slash command (`.claude/commands/`) and a build standard (`Resources/Build Standards/`). Guards are `.claude/settings.json`, hooks, git hooks, `Vault/Scripts/validate.sh` and the tests it runs (`Vault/Scripts/tests/`). Every such change counts, however small. These files are the maintainer's; a clone's own work lives in `Workspace/`.
2. **Can't be taken back.** It sends, publishes, deletes or spends.
3. **Client work only:** it makes a claim in a regulated area (legal, financial or health) or promotes a regulated product, or it is a foundation piece that later work is built on (brand positioning, a visual direction, a strategy, a research brief). A skill may list what counts in its field. It never adds or removes a review.

Everything else is not risky, including a lookup, a draft in `02 Working/` and an edit to a plain document or to a script that is not a guard. Unsure → treat the job as risky. A risky job is never small work (AGENTS.md § Identity).

**Who decides.** The Orchestrator picks the row when the job comes in and says so in one line with the reason ("Risky: it edits an SOP. Checkpoint A before drafting, Checkpoint B after."). The user can overrule it either way.

**What counts as a review.** Only Checkpoint A, Checkpoint B and the QA Gate. These do not count and are never a reason to skip one:

- Self-review with `code-minimalism-review` or `code-quality-review`, and ordinary testing.
- A reconcile call to @{SeniorAdviser} (§ How to treat the Senior Adviser's advice), or a QA re-review after a FLAGGED or BLOCKED verdict. Each is part of the review it follows.
- A skill's own use of @{SeniorAdviser} inside its method (the `improve` skill's panel mode).

@{QAComplianceReviewer}'s reviews carry no checkpoint of their own.

Other files use **full-pipeline work** for any job that is not small work (AGENTS.md § Identity). That is a wider group than risky jobs: a full-pipeline job that is not risky is planned and tracked as usual and gets no checkpoint.

> **Acceptance note — SOP-tier protection is deliberately behavioural-only.** The permission
> config auto-allows SOP edits (`Edit(Resources/**)` in `.claude/settings.json`, alongside
> `Edit(Workspace/Projects/**)`, `Edit(Workspace/Inbox/**)` and `Edit(Vault/**)`), and no `.claude/**` write grant
> exists — `.claude/` writes prompt by design (Vault/Rules/all-agents.md § Vault Structure). The only
> at-point-of-edit friction on an SOP file is the folder-tier `Resources/SOPs/AGENTS.md`
> backstop; the operative protection is this SOP's Checkpoints A and B. This asymmetry is a
> recorded decision, not an oversight — do not "fix" it by adding config-level denies on
> `Resources/**` without a maintainer decision, and never de-duplicate `Resources/SOPs/AGENTS.md`
> away (settled 04/08/2026, GOV-03).

## The two checkpoints

1. **Checkpoint A — before substantive work.** After orientation (file reads, fetches, clarifying questions) but *before* writing, committing, or declaring an interpretation. The persona returns a checkpoint request to the Orchestrator with their intended approach; the Orchestrator dispatches the Senior Adviser and routes the verdict back.
2. **Checkpoint B — before declaring done.** After the deliverable is **durable** (file written, brief saved, image set produced). The persona returns a checkpoint request to the Orchestrator for a final review before handoff; the Orchestrator dispatches the Senior Adviser and routes the verdict back.

When the Orchestrator does the work itself, or a plain helper does it, the Orchestrator dispatches each checkpoint directly at the same two points.

**The one exception — hiring.** A hire keeps its own mix, which is more than two reviews: @{SeniorResearcher} gets Checkpoints A and B on the role brief, @{HRLead} gets Checkpoint A only, before drafting the persona from that brief, and @{QAComplianceReviewer} gives the draft a plain review outside the QA Gate. The [Persona Template SOP](Persona%20Template%20SOP.md) § Hiring Pipeline owns this exception.

---

## How to invoke the Senior Adviser

On receiving a persona's checkpoint request, the Orchestrator dispatches the registered **Senior Adviser** agent type — the persona file, response-shape rules, and model pin travel with the type, so no pasted preamble or model override is needed:

```
Agent(
  subagent_type: "Senior Adviser",
  description: "@{SeniorAdviser} advisor checkpoint [A|B]",
  prompt: "<full task context — what the Orchestrator routed, what you've learned so far>
           <current plan or draft>
           <specific question you want the Senior Adviser to answer>"
)
```

The Orchestrator narrates the checkpoint in the consulting persona's voice so the user can see when advice is being sought:

> "Checkpoint A — consulting @{SeniorAdviser} before drafting."

---

## Checkpoint-request contract

The checkpoint is a three-leg handoff. The consulting persona never calls the `Agent` tool — it requests, and the Orchestrator dispatches.

- **Persona → Orchestrator (the request):** the task context, a pointer to the current plan or draft, the specific question, and which checkpoint this is (A or B).
- **Orchestrator → Odin (the dispatch):** the persona's request, dispatched via the registered Senior Adviser agent type (the block above).
- **Odin → Orchestrator → persona (the return):** Odin's ≤100-word enumerated verdict, which the Orchestrator routes back to the persona, narrated in the persona's voice.

If a dispatch fails, the Orchestrator owns the retry per the [Odin Fallback SOP](Odin%20Fallback%20SOP.md) (Step 1).

---

## How to treat the Senior Adviser's advice

- **Give it serious weight.** A passing self-test is not evidence the advice is wrong — it's evidence your test doesn't check what the advice is checking.
- **Don't silently override.** If primary-source evidence in your transcript contradicts the advice (the file says X, the data shows Y), surface the conflict in one more call to @{SeniorAdviser}: *"I found X, you suggested Y, which constraint breaks the tie?"* A reconcile call is cheaper than committing to the wrong branch.
- **Two calls at most.** On a risky job that is not client work, plan for exactly two @{SeniorAdviser} calls (Checkpoint A + Checkpoint B); on risky client work, one (Checkpoint A). More than three means either the task was misrouted or the persona is thrashing — loop back to @{Orchestrator}.

---

## Response-shape rules for the Senior Adviser

These are enforced in the Senior Adviser's persona file and must not be relaxed without the Orchestrator's approval — they are the cost-control lever:

- **≤100 words.**
- **Enumerated steps, not prose explanations.**
- **Name the risk or missing constraint**, not a style preference.
- **Evidence-anchored** — weight what's in the transcript over hypotheticals.
- **Reconcile explicitly** when the persona's evidence contradicts earlier advice.

---

## Cost notes

- Flagship-model subagent calls bill at that model's rates, but only for the advisor turn. The persona's own output stays on the persona's pinned model.
