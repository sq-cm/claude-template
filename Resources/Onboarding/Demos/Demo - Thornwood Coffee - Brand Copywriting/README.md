# Thornwood Coffee — Brand Copywriting

## What this is
A brand copywriting project with an intentional @{SeniorAdviser} checkpoint built in. You cannot declare this done without running Checkpoint A (before drafting) and Checkpoint B (before finalising). That's the point.

## Learning objectives
- How the Brand Strategist and the Copywriter hand off to each other
- **How a persona requests Checkpoint A and Checkpoint B from the Orchestrator**, which dispatches the Senior Adviser and routes the verdict back. This is the core quality gate.
- How checkpoint log entries are written
- How repo consultation works (Resources/Git/INDEX.md)

## What's already done
- Client brief (01 Briefs/)
- The Brand Strategist's brand positioning: tone defined, audience section missing
- The Copywriter's copy doc: 3 of 6 hero headlines written; a pending Checkpoint B section at the end
- Checkpoint log: an example request, plus one earlier Checkpoint A entry (from Remi's handoff) kept to show the format. That entry does not approve headlines 4–6.

## What you need to complete

You give every instruction to the Orchestrator. You never address the Senior Adviser yourself.

### Step 1 — Brand Strategist's section
1. Ask the Orchestrator to continue (see "How to start" below)
2. The Brand Strategist completes the **Target Audience** section of `02 Working/remi-brand-positioning.md` (marked TODO)

### Step 2 — Checkpoint A (before the Copywriter drafts options 4–6)
3. Open `02 Working/checkpoint-log.md` and read the example request and Entry 1
4. The Copywriter orients, then returns a Checkpoint A request to the Orchestrator with the four fields shown in the log
5. The Orchestrator dispatches the Senior Adviser and routes the verdict back to the Copywriter
6. Log the request and the verdict in the log's pending Checkpoint A entry

### Step 3 — Copywriter's copy
7. Open `02 Working/finn-copy-doc.md`
8. The Copywriter completes headlines 4–6 using the Brand Strategist's positioning and the Checkpoint A verdict, and saves all six headline and subheadline pairs

### Step 4 — Checkpoint B (before declaring done)
9. The Copywriter returns one Checkpoint B request to the Orchestrator for a review of the completed copy doc
10. The Orchestrator dispatches the Senior Adviser and routes the verdict back
11. Log the request and the verdict in the log's Checkpoint B entry, then the Copywriter applies any revisions it recommends

### Step 5 — Deliver
12. After Checkpoint B, with the finished copy still in `02 Working/finn-copy-doc.md`, ask the Orchestrator for final QA. The Orchestrator dispatches the QA Compliance Reviewer to review the copy doc.
13. If the reviewer returns FLAGGED, revise the copy and resubmit it. If it returns BLOCKED, resolve the blockers and resubmit.
14. When the reviewer returns PASS, the Project Manager records it. The verdict does not go in `checkpoint-log.md`, and the copy doc is not edited to show it.
15. Move the reviewed copy, unchanged, to `03 Deliverables/Brand Copy — Thornwood Coffee.md`

## How to start
Tell the Orchestrator: *"Continue the Thornwood Coffee brand copy — I need the Brand Strategist to finish the audience section, then the Copywriter to complete the headlines."*

**Work in a copy.** Before any work, the Orchestrator copies this folder into `Workspace/Projects/` (`cp -R "Resources/Onboarding/Demos/Demo - Thornwood Coffee - Brand Copywriting" Workspace/Projects/`, skipped if `Workspace/Projects/Demo - Thornwood Coffee - Brand Copywriting/` already exists). Every path in "What you need to complete" means the copy, not this folder.

## Repo consultation note
Before Finn drafts, check `Resources/Git/INDEX.md` for any repos tagged `copywriting` or `brand-voice`. Narrate what you found and what (if anything) you applied. Log this in the checkpoint log.
