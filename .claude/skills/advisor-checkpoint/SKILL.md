---
name: advisor-checkpoint
description: Fill-in form for a Checkpoint A or B request to the Senior Adviser (Odin), and the shape of his reply. Use when building a checkpoint request on a risky job, whether a helper returns it or the Orchestrator sends it, and when a fresh general-purpose helper stands in for the Senior Adviser on a review that concerns him. Not for deciding whether a job gets a checkpoint; that is the Advisor Checkpoints SOP § When to run a checkpoint. Not for the QA Gate on client work.
---

# Advisor checkpoint

The [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) owns the rules: which jobs get a checkpoint, who sends the request, and how to treat the advice. This skill holds the form. The Senior Adviser has no Skill tool, so he reads this file by path.

## Request form

Fill every field. If a field can't be filled, say what is missing in the question.

```
Checkpoint: A | B
Reviewed: plan | finished diff
Reviewer: Senior Adviser | fresh general-purpose helper (stand-in)
Files:
  - <absolute path>
Question: <the exact question to answer>
Settled, do not reopen:
  - <decision, DD/MM/YYYY, who settled it>
Context: <what the Orchestrator routed and what has been learned so far>
```

- **Checkpoint and Reviewed.** Checkpoint A reviews the plan, before substantive work. Checkpoint B reviews the finished diff, once the work is durable (SOP § The two checkpoints).
- **Reviewer.** The Senior Adviser, unless the job changes `.claude/agents/senior-adviser.md`, the Odin Fallback SOP, or a rule in the Advisor Checkpoints SOP about how he is consulted or reviewed. Then a fresh `general-purpose` helper with no prior context stands in (SOP § Reviews that concern the Senior Adviser). Give the stand-in this form and the reply shape below.
- **Files.** Absolute paths to every file the plan touches or the diff changes, so the reviewer can Read and Grep them.
- **Question.** One exact question. Put the brief's checkable criteria in it; the reviewer rules on those first.
- **Settled, do not reopen.** Decisions the user or an earlier review has already made. When the work touches an audit or plan, include the "considered and rejected" sections of `Vault/Plans/README.md` (a clone-local file) or point to them by path. A checkpoint without them once reopened a decision rejected twice before (row dated 04/08/2026 in the clone-local `Vault/Memory/odin-misses.md`).
- **Context.** The task context the SOP's checkpoint-request contract asks for.

## Reply shape

These rules come from the Senior Adviser's persona file and SOP § Response-shape rules, which own them:

- **≤100 words.**
- **Enumerated steps, not prose explanations.**
- **Name the risk or missing constraint**, not a style preference.
- **Evidence-anchored**: weight what's in the transcript over hypotheticals.
- **Reconcile explicitly** when the requester's evidence contradicts earlier advice.
- **Check before asserting**: before saying something is missing, orphaned or broken, confirm it with Glob or Grep, resolving paths from the citing file. Rule on the brief's checkable criteria first, and label each point checked or judgement.
- **Deliverable length**: within the ≤100-word cap, cover the substance of the question asked; no filler, recap or boilerplate.

```
Checkpoint <A|B>: <subject>
1. [checked] <risk or missing constraint, with file:line>
2. [judgement] <risk or missing constraint, and why>
```

## Example

Illustrative; the plan number and line are made up.

Request:

```
Checkpoint: B
Reviewed: finished diff
Reviewer: Senior Adviser
Files:
  - /…/Claude - TEMPLATE/Resources/SOPs/QA Gate SOP.md
  - /…/Claude - TEMPLATE/Vault/Scripts/validate.sh
Question: Does every new link resolve, and does the SOP still route FLAGGED verdicts to a re-review?
Settled, do not reopen:
  - One verdict file per review (user, 21/12/2026)
Context: Plan 312 step 3; validate.sh passes Checks 6 and 7.
```

Reply:

```
Checkpoint B: QA Gate SOP verdict records
1. [checked] QA Gate SOP.md:88 links to a folder that doesn't exist; create it or fix the path.
2. [judgement] FLAGGED routing unchanged; no further risk seen.
```
