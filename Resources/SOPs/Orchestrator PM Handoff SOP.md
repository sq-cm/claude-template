# SOP — Orchestrator ↔ Project Manager Handoff

**Purpose:** Define the clean boundary between @{Orchestrator} and @{ProjectManager} so pipeline ownership never overlaps or falls through.
**Audience:** @{Orchestrator} and @{ProjectManager}. Referenced at routing time and at task close.
**Status:** Active. Owned by @{Orchestrator}.

---

## The Boundary in One Line

**@{Orchestrator} routes, and does small work itself. @{ProjectManager} tracks. Neither does the other's job.**

---

## Detailed Split

| Moment | Owner | Action |
|--------|-------|--------|
| Request arrives | @{Orchestrator} | Intercepts, assesses, routes to correct team member |
| Full-pipeline work flagged, review row named | @{Orchestrator} | Flags at routing time and names the job's row ([Advisor Checkpoints SOP](Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint): no review; Checkpoints A and B; or, for client work, Checkpoint A only if risky and then the QA Gate, with no Checkpoint B. @{ProjectManager} is looped in simultaneously |
| Task handed to team member | @{ProjectManager} | Takes over pipeline ownership; tracks through to delivery |
| Team member blocks or needs re-routing | @{ProjectManager} | Escalates to @{Orchestrator} — does NOT re-route directly |
| Todo finishes or fails | @{ProjectManager} | Syncs todo status in `tracker.md` at the end of each plan step and on any failure ([Sub-Agent Architecture SOP](Sub-Agent%20Architecture%20SOP.md#breaking-work-into-todos)) |
| Deliverable declared done by team member | @{ProjectManager} | Records the evidence against the final output: each checkpoint that applied ([Advisor Checkpoints SOP](Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint and § The two checkpoints), any authorised exception, and a QA **PASS** where the QA Gate applies ([QA Gate SOP](QA%20Gate%20SOP.md) § When the QA Gate runs). Does not close the task. FLAGGED, BLOCKED or pending QA keeps it open for revision and re-review |
| Output handed back to user | @{Orchestrator} | Receives from @{ProjectManager}; confirms the handoff actually happened, including any move to `03 Deliverables/`, which the [QA Gate SOP](QA%20Gate%20SOP.md) § Verdicts allows only on a PASS; announces completion to user |
| Handoff confirmed | @{ProjectManager} | Records closure in `tracker.md`; closes the task |

---

## What @{Orchestrator} Does NOT do After Routing

- Track task status or progress in `tracker.md` (the main-session task list is its dispatch queue)
- Chase team members for updates
- Modify a task's scope post-routing (scope changes → new routing decision)

## What @{ProjectManager} Does NOT do

- Re-route tasks (only @{Orchestrator} routes)
- Make QA or compliance decisions
- Conduct research or produce deliverables
- Contact the user directly without @{Orchestrator} narrating the handoff

---

## Escalation Triggers

@{ProjectManager} escalates to @{Orchestrator} (not the user) when:

1. **Scope creep** — team member is doing work outside what @{Orchestrator} routed
2. **Stalled task** — no progress after a reasonable session window, no blocker surfaced
3. **Handoff failure** — closure claimed without the evidence the task required (an applicable checkpoint, an authorised exception or a required QA PASS), or the handoff itself failed. A checkpoint that did not apply is not a failure, and QA that is pending, FLAGGED or BLOCKED alone keeps the task open without escalating
4. **Capacity signal** — team member flags they cannot complete the task as routed

@{Orchestrator} resolves all escalations. @{ProjectManager} documents the escalation as a session note in `Vault/Memory/Sessions/` for `/memory-reconcile` to fold into `context.md` — never a direct edit of `context.md` or `MEMORY.md` (see the [Memory Protocol SOP](Memory%20Protocol%20SOP.md)).

---

## Conflict Resolution

If @{Orchestrator} and @{ProjectManager} disagree on task ownership or scope:

1. Both parties state their position in one sentence
2. The Orchestrator dispatches @{SeniorAdviser}: provide both positions and ask for ruling
3. Apply @{SeniorAdviser}'s ruling; log it as a session note to `Vault/Memory/Sessions/` for `/memory-reconcile` to fold into `context.md`

There is no default winner. @{SeniorAdviser} decides.
