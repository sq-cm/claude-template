---
name: queue
description: Sets up a session queue that runs big work as parts, one after another, each in a fresh session that starts the next. Use when a plan is marked multi-session, when the user says "run this as a queue" or "multi-session plan", or types /queue. Not for helpers inside one session that edit separate files; those run side by side.
---

# /queue

The Orchestrator runs this itself when an approved plan is marked multi-session or the user asks for a queue. Typing `/queue` is optional. Only the main session runs it: sub-agents can't start sessions (`subagent-session-guard.sh` blocks them).

A queue is a file in `Vault/Queues/` (git-ignored) that each fresh session reads and follows. The queue file and the handoffs are the source of truth. A claude-mem work-state list is a mirror, kept only where its tools exist.

## When to use it

- An approved plan carries the multi-session marker: 2+ big parts that each need their own reviews, or too big for one session.
- The user says "run this as a queue".

Inside one session, helpers still run side by side when they edit separate files (`AGENTS.md` § Parallel Fan-Out).

## Steps

1. **Check the parts.** Take the list: plan numbers, or task parts with a done-when each. Every part must exist and be ready.
   - Plan: its row in `Vault/Plans/README.md` starts with `TODO` and its plan file exists.
   - Task: it has a written brief (path) and a done-when check.
   Anything missing → ask the user before writing the queue.
2. **Write the queue file** at `Vault/Queues/<YYYY-MM-DD>-<slug>.md` from [queue-template.md](queue-template.md). Fill in every `<…>`:
   - the parts in order, with any dependencies between them;
   - the user's rulings that bind the run (grill-me answers, plan approval), dated;
   - the pipeline per part type (keep only the branches the queue uses);
   - where status lives: the queue file's own part list; for plans, the README rows too; the claude-mem list only if `work_state_write` exists in this session;
   - the stop rules.
   Delete template guidance lines that don't apply. Don't leave a `<…>` placeholder, apart from the fields a session fills in later (the problem-log line, the `BLOCKED` row).
3. **Start the first session** with the prompt `Read <queue file path> and follow it.` Try the routes in this order and stop at the first that works:
   1. **Claude app.** If `mcp__ccd_session__start_session` is deferred, load it with one `ToolSearch` (`select:mcp__ccd_session__start_session`). Call it with `initiation: "user_asked"` (the user approved the queue, so it starts at once with no card), `context: "fresh"`, `use_worktree: false`, a title `Queue: <slug> part 1`, and the prompt. The new session nests under this one; the template's step 0 has it detach itself, so a long queue doesn't become a chain of nested sessions waking each other.
   2. **Orca.** `orca agent launch --agent claude --worktree "path:<vault root>" --prompt "<prompt>" --json`. Check `result.prompt.outcome` is `journaled` or `handed-to-terminal`. Orca only launches into folders it already knows (`selector_not_found` otherwise). Reply lost → re-issue with `--retry-launch <operationId>`; never a second fresh launch.
   3. **Paste text.** Print one line: "Open a new Claude Code session in `<vault root>` and paste: `<prompt>`".
4. **Tell the user** which route ran and what they'll see: a new session that started by itself (app), a new Orca tab, or the line to paste. Then stop; the queue runs from its file.

## The 200k soft limit

A session in this vault gets a soft-limit message from hooks when Claude Code first tries to auto-compact between about 180k and 300k tokens (auto-compaction is blocked in that band, so nothing is cut off mid-task). Outside the band there is no message. The queue template says what to do when it appears. Background: [Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Long unattended runs.
