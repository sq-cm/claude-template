---
name: writing-plans
description: Use when you have a spec or requirements for a multi-step task, before touching code. Not for exploring whether to build; use brainstorming. Not for interrogating a design; use grill-me.
---

<!-- Upstream provenance and vault adaptations: see UPSTREAM.md in this folder. Read it before any resync. -->

# Writing Plans

## Overview

Write comprehensive implementation plans assuming the engineer has zero context for our codebase and questionable taste. Document everything they need to know: which files to touch for each task, code, testing, docs they might need to check, how to test it. Give them the whole plan as bite-sized tasks. DRY. YAGNI. TDD. No worker commits.

Assume they are a skilled developer, but know almost nothing about our toolset or problem domain. Assume they don't know good test design very well.

**Length calibration (vault adaptation):** comprehensive means complete, not long — cover what the engineer needs and stop; keep the connecting prose lean. This calibrates prose only, never code blocks: repeat code wherever a task needs it, exactly as the No Placeholders section requires.

**Announce at start:** "I'm using the writing-plans skill to create the implementation plan."

> **Vault depth rule:** Only the Orchestrator dispatches sub-agents. A dispatched helper running this skill dispatches none itself and returns any fan-out it needs as a spec to the Orchestrator (Vault/Rules/all-agents.md § Sub-Agent Depth).

**Context:** If working in an isolated worktree, it should have been created by the Orchestrator at execution time.

**Save plans to:** `Vault/Plans/YYYY-MM-DD-<feature-name>.md`
- Create the folder if absent; it is git-ignored by design.
- (User preferences for plan location override this default)

## Scope Check

If the spec covers multiple independent subsystems, it should have been broken into sub-project specs during brainstorming. If it wasn't, suggest breaking this into separate plans — one per subsystem. Each plan should produce working, testable software on its own.

## File Structure

Before defining tasks, map out which files will be created or modified and what each one is responsible for. This is where decomposition decisions get locked in.

- Design units with clear boundaries and well-defined interfaces. Each file should have one clear responsibility.
- You reason best about code you can hold in context at once, and your edits are more reliable when files are focused. Prefer smaller, focused files over large ones that do too much.
- Files that change together should live together. Split by responsibility, not by technical layer.
- In existing codebases, follow established patterns. If the codebase uses large files, don't unilaterally restructure - but if a file you're modifying has grown unwieldy, including a split in the plan is reasonable.

This structure informs the task decomposition. Each task should produce self-contained changes that make sense independently.

## Task Right-Sizing

A task is the smallest unit that carries its own test cycle and is worth a
fresh reviewer's gate. When drawing task boundaries: fold setup,
configuration, scaffolding, and documentation steps into the task whose
deliverable needs them; split only where a reviewer could meaningfully
reject one task while approving its neighbor. Each task ends with an
independently testable deliverable.

## Bite-Sized Task Granularity

**Each step is one action (a few minutes of work for a person; this sets step size and is not a duration to write into the plan):**
- "Write the failing test" - step
- "Run it to make sure it fails" - step
- "Implement the minimal code to make the test pass" - step
- "Run the tests and make sure they pass" - step
- "Hand back: leave the changes in the working tree" - step

## Plan Document Header

**Start every plan with this header:**

```markdown
# [Feature Name] Implementation Plan

> **For agentic workers:** Execute this plan task-by-task. In this vault, per-task sub-agent dispatch is the Orchestrator's job — a dispatched helper executes inline and returns to the Orchestrator between tasks. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** [One sentence describing what this builds]

**Architecture:** [2-3 sentences about approach]

**Tech Stack:** [Key technologies/libraries]

**Spec:** [path to the spec/design doc this plan implements — the plan
argues from the spec, so the spec travels with it; executors read both]

## Global Constraints

[The spec's project-wide requirements — version floors, dependency limits,
naming and copy rules, platform requirements — one line each, with exact
values copied verbatim from the spec. Every task's requirements implicitly
include this section.]

Any step that needs a human approval moment follows Sub-Agent Runs and Permissions SOP § Auto mode and permissions: name the action and why, and never write "exit auto mode" as a routine step.

Agent-run steps carry routing, parallel vs sequential and dependencies, not wall-clock figures; any time figure follows Vault/Rules/all-agents.md § Time Estimates & Status.

## Review Focus

[Up to five input classes or failure modes the spec implies but no task's
tests exercise that are most likely to bite a person using this software
— one line each, naming the input or condition and the behavior a
reasonable person would expect, most likely first. The spec is a vision
document: it says what the software must do, not everything it will
meet, and its silence on an input is not permission for that input to
break the program. Write the list here, once, with the spec in front of
you. Then, for each line, add the test that pins it to the task that
owns the code, in that task's own step style.]

---
```

## Task Structure

````markdown
### Task N: [Component Name]

**Files:**
- Create: `exact/path/to/file.py`
- Modify: `exact/path/to/existing.py:123-145`
- Test: `tests/exact/path/to/test.py`

**Interfaces:**
- Consumes: [what this task uses from earlier tasks — exact signatures]
- Produces: [what later tasks rely on — exact function names, parameter
  and return types. A task's implementer sees only their own task; this
  block is how they learn the names and types neighboring tasks use.]

- [ ] **Step 1: Write the failing test**

```python
def test_specific_behavior():
    result = function(input)
    assert result == expected
```

- [ ] **Step 2: Run test to verify it fails**

Run: `pytest tests/path/test.py::test_name -v`
Expected: FAIL with "function not defined"

- [ ] **Step 3: Write minimal implementation**

```python
def function(input):
    return expected
```

- [ ] **Step 4: Run test to verify it passes**

Run: `pytest tests/path/test.py::test_name -v`
Expected: PASS

- [ ] **Step 5: Hand back**

Leave the changes in the working tree. Workers run no git command that writes; the Orchestrator checks the diff, stages the files by name and commits (Sub-Agent Architecture SOP § Parallel writers).
````

## No Placeholders

Every step must contain the actual content an engineer needs. These are **plan failures** — never write them:
- "TBD", "TODO", "implement later", "fill in details"
- "Add appropriate error handling" / "add validation" / "handle edge cases"
- "Write tests for the above" (without actual test code)
- "Similar to Task N" (repeat the code — the engineer may be reading tasks out of order)
- Steps that describe what to do without showing how (code blocks required for code steps)
- References to types, functions, or methods not defined in any task

## Remember
- Exact file paths always
- Complete code in every step — if a step changes code, show the code
- Exact commands with expected output
- DRY, YAGNI, TDD; no worker commits

## Self-Review

After writing the complete plan, look at the spec with fresh eyes and check the plan against it. This is a checklist you run yourself — not a subagent dispatch.

**1. Spec coverage:** Skim each section/requirement in the spec. Can you point to a task that implements it? List any gaps.

**2. Placeholder scan:** Search your plan for red flags — any of the patterns from the "No Placeholders" section above. Fix them.

**3. Type consistency:** Do the types, method signatures, and property names you used in later tasks match what you defined in earlier tasks? A function called `clearLayers()` in Task 3 but `clearFullLayers()` in Task 7 is a bug.

**4. Review Focus:** For each input class or failure mode the spec implies, is there a task whose tests exercise it? The uncovered ones most likely to bite a person, up to five, go in the Review Focus section, and each line there gets its test added to the owning task. An empty section means you checked and found none, not that you skipped the check.

**5. Approval checklist:** If the work is full-pipeline work, check the plan against `AGENTS.md` § Default Mode, "Plan checklist — full-pipeline work", and fix every gap before the Execution Handoff. Owner: the Orchestrator tracks through delivery.

If you find issues, fix them inline. No need to re-review — just fix and move on. If you find a spec requirement with no task, add the task.

## Execution Handoff

After saving and self-reviewing the plan, link it for your human partner
to read. If they have already explicitly supplied an execution method, ask
them to review the plan and confirm it captures what they want; wait for that
review before implementation, then use the preserved method. Otherwise, ask
them to review the plan and choose an execution method before implementation.

**When no execution method has already been supplied:**

**"Plan complete and saved to `Vault/Plans/<filename>.md`. Please review the plan. Which execution approach would you prefer?**

**1. Orchestrator-dispatched** - return this plan to the Orchestrator, who dispatches sub-agents for the tasks, sized and sent in waves as Sub-Agent Architecture SOP § Breaking work into todos says, with review between tasks

**2. Inline execution** - execute tasks in this session (a dispatched helper, or the main session when every task is small work per AGENTS.md § Identity), batch execution, pausing between batches for review

**For this plan I recommend <one of the two>, because <one sentence from the plan: how much the tasks depend on each other's interfaces, how many there are, what a shipped mistake would cost>. Does the plan capture what you want, and which approach should we use?"**

**When an execution method has already been supplied:**

**"Plan complete and saved to `Vault/Plans/<filename>.md`. Please review the plan. Does it capture what you want?"**

**If Orchestrator-dispatched chosen:**
- Return the plan to the Orchestrator
- The Orchestrator dispatches the tasks and reviews between them

**If Inline execution chosen:**
- Execute tasks in this session task-by-task
- Batch execution, pausing between batches for review
