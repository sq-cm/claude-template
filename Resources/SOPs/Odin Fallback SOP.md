# SOP — Odin Fallback (Adviser Unavailable)

**Purpose:** Define team behaviour when an Advisor Checkpoint cannot complete — model unavailable, timeout, or empty response.
**Audience:** The Orchestrator, who dispatches @{SeniorAdviser}, owns the retry, and performs the self-review substitute when the adviser is unavailable.
**Status:** Active. Owned by the Orchestrator.

---

## When this SOP applies

Invoke this fallback when an Advisor Checkpoint call:
- Returns an error (model overloaded, API timeout, invalid response)
- Returns a blank or clearly truncated response (< 3 enumerated items)
- Does not complete within a reasonable session window

> **Not this fallback:** a usage-credits error is a fixed failure, not a transient outage — retrying will fail identically: the Senior Adviser pins `claude-fable-5-2`, and on Team plan Standard seats Fable models need usage credits. No retry and no self-review substitute; report it to the user as a blocker (the fix is credits, or a local choice for the Senior Adviser: `bash Vault/Scripts/model-choices.sh set SeniorAdviser claude-opus-5-6 xhigh`; see the [Persona Template SOP](Persona%20Template%20SOP.md) § Model assignment). A content refusal, where a gatekeeper declines to review the material itself, is handled the same way, whether at an Advisor Checkpoint or the QA Gate (none observed as at 10/11/2026). No retry, no self-review substitute and no inline QA; report it to the user as a blocker. For a Senior Adviser content refusal, the user rules per case whether to run that one check on `claude-opus-5-6` at `effort: xhigh`. A QA Compliance Reviewer content refusal has no way back: the QA Compliance Reviewer already runs on `claude-opus-5-6`. The Senior Adviser's way back is a temporary local choice, `bash Vault/Scripts/model-choices.sh set SeniorAdviser claude-opus-5-6 xhigh`, never a per-call `model` or `effort`. As soon as the check returns, run `bash Vault/Scripts/model-choices.sh set SeniorAdviser default`. Check 10 reads the staged copy, so it doesn't warn while the choice is in place.

---

## Fallback Procedure

### Step 1 — Retry once

The Orchestrator re-invokes the @{SeniorAdviser} agent call with identical prompt. If it succeeds, continue normal workflow. Log nothing.

### Step 2 — Self-review if retry fails

If the Orchestrator's second call also fails, the Orchestrator performs a structured self-review in place of @{SeniorAdviser}, on the plan or finished work it was about to send. It starts with yes/no checks, where they apply, and records each result:

- `bash Vault/Scripts/validate.sh` passes
- the regression tests in `Vault/Scripts/tests/` that touch the changed files pass
- every file the plan or work names exists (check with Glob or `ls`)

A failing check is fixed before going on. Then the judgement part:

1. Re-read the plan or deliverable as if seeing it for the first time
2. Answer these three questions explicitly in their response:
   - *What is the highest-risk assumption in this work?*
   - *What would break if that assumption is wrong?*
   - *Is there a simpler approach I haven't considered?*
3. If the answer to any question surfaces a real concern, address it before proceeding

### Step 3 — Flag the fallback

After completing the self-review, the Orchestrator notes the fallback inline:

```
⚠️ Advisor Checkpoint [A|B] — adviser unavailable. Self-review substituted. Risk: [one-line summary].
```

### Step 4 — Log to memory

Append an entry to `Vault/Memory/odin-fallbacks.md`. If the file is absent, create it with a short heading and a one-line comment saying it logs times the Senior Adviser could not be reached; `odin-misses.md` is the separate log of what he missed. Each entry uses these columns:

```
| Date | Persona | Checkpoint | Reason | Self-review risk noted |
```

---

## What does NOT change

- The task still proceeds — fallback is not a blocker
- Checkpoint B (before declaring done), where the job has one, still requires the self-review even if Checkpoint A was also a fallback
- The Orchestrator's tracking obligations are unchanged

---

## Escalation

If @{SeniorAdviser} is unavailable for 3+ consecutive checkpoints across a session, surface this to the user before continuing further work. Model availability may be a broader issue requiring a session restart.
