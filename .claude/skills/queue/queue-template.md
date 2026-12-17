# Run queue: <title>

Written <DD/MM/YYYY> by <who> with `/queue`. Git-ignored working file; delete it only when every row is `DONE`. Approved plan: `<path, or none>`.

## What the user decided

- <DD/MM/YYYY, source (grill-me, plan approval)>: <ruling>
- <…>

One fresh session per part, one part at a time. You are one of those sessions.

## The queue

Order: **<part 1> → <part 2> → …**

| # | Part | Type | Brief or plan file | Done when | Status |
| :- | :- | :- | :- | :- | :- |
| 1 | <name> | plan / task | `<path>` | <check> | TODO |

- Status lives in this table. <Plans only: the part's row in `Vault/Plans/README.md` too, kept in step.> <claude-mem only: the work-state list `<name>` mirrors it; update both.>
- Strictly one part at a time. Parts share one checkout. Cut each branch from `main` only after the previous part has merged.

## What you do

0. **Detach (desktop app only).** A session started with the app's start-session tool nests under the session that started it: that session is woken each time this one ends a turn, and archiving it archives this one. If `printenv CLAUDE_CODE_ENTRYPOINT` prints `claude-desktop`, load `mcp__ccd_session_mgmt__detach_session` (one `ToolSearch` with `select:mcp__ccd_session_mgmt__detach_session` if deferred) and call it once with `session_id` `"self"`. Already top-level → go on. Tool missing or refused → say so in one line and go on; never retry.
1. **Pick your part.** Find the first row in the table whose status is not `DONE`. A status is the first word of its cell. `TODO` → that row is your part. No such row → "Queue empty". Anything else (`BLOCKED`, or a status you don't recognise) → stop here: tell the user which row it is and its reason, change no row, keep this file and the mirror, and don't start a session. This is not "If you have to stop"; nothing new has gone wrong. Only the user's resolution, written into this file with the row set back to `TODO`, restarts the queue, and the re-test in step 2 still runs.
2. **Re-test before acting.** `git status --short` is empty, the branch is `main`, `git pull` is current, there's no leftover branch for your part, and `gh pr list` shows no open PR for it. Run the part's own drift check if it has one. Anything off → "If you have to stop".
3. **Run the part.**
   - **Plan part:** the plan pipeline. Checkpoint A on the plan before any change, where the part's row gives one (`Resources/SOPs/Advisor Checkpoints SOP.md` § When to run a checkpoint; must-fixes go into the plan file first) → branch → build (governance edits by the Orchestrator, code by the owning persona; workers don't commit) → check the persona's claims against git and re-run the plan's verification yourself → Checkpoint B on the diff, where the row gives one → push, open the PR (`gh pr create --body-file`), add the CHANGELOG line once the PR number exists, push, squash-merge → confirm the commit is on `main` → mark the README row `DONE`.
   - **Task part:** brief → Checkpoint A where the part's row gives one (`Resources/SOPs/Advisor Checkpoints SOP.md` § When to run a checkpoint) → persona → verify the done-when yourself → Checkpoint B where the row gives one → QA Gate when a Deliverable is involved.
   - Inside a session, run helpers side by side when they edit separate files (`AGENTS.md` § Parallel Fan-Out).
   - A part's own instructions win over this list where they differ, but they can't waive a checkpoint the SOP requires or the QA Gate.
   - Mark the part's row `DONE` with the PR number or output path.
4. **Intake rules.** The rulings above cover the parts as written. Skip grill-me and plan approval for them and log the skip with this file's path. New scope, a design choice the part leaves open, or a STOP condition goes to the user.
5. **Start the next session**, only after your part is finished and `main` is clean. Prompt: `Read <this file's path> and follow it.` Routes, in order:
   1. Claude app: `mcp__ccd_session__start_session` (load it with `ToolSearch` if deferred) with `initiation: "user_asked"`, `context: "fresh"`, `use_worktree: false`. It starts by itself, no card.
   2. Orca: `orca agent launch --agent claude --worktree "path:<vault root>" --prompt "<prompt>" --json`; check `result.prompt.outcome` is `journaled` or `handed-to-terminal`. Reply lost → `--retry-launch <operationId>`, never a second fresh launch.
   3. Paste text: end with "Open a new Claude Code session in `<vault root>` and paste: `<prompt>`".

   In your last message, tell the user which part you finished (PR number or output) and how the next session started. Then stop: don't start another part in your own session.

## Things that will trip you

- <Lessons from earlier runs that apply to these parts.>
- `main` is PR-protected and squash-only. Even a CHANGELOG line rides on the part's PR.
- `.claude/` writes prompt by design. A refusal is a stop, not something to work around.
- Sub-agents run in the background and die if the machine sleeps; resume them by ID rather than re-dispatching.

## The 200k soft limit

When a `SOFT LIMIT (200k) REACHED` message appears, it overrides the general note that you don't need to wrap up early. Finish only the tool call or edit you are in the middle of; don't start the next sub-task. Then run `/handoff-save`. Its Next Concrete Action must say where the part is up to (branch, last commit, which checkpoint) and end with: "then continue the queue per `<this file's path>`". `/handoff-save` starts the one fresh session itself (its soft-limit clause: no question, no card); don't launch another. Then stop. Mid-way through something that can't pause safely → hand off at once and say so in the handoff.

## Reporting problems

Nobody is watching this session, so a line in `Vault/Logs/problems.md` (git-ignored) is how the user finds out that something around it was broken: a file that should be there and isn't, a login that fails, a tool that fails without an error. Add one line per problem, at the end of the file (create it if it isn't there):

`- DD/MM/YYYY HH:MM | <this file's name> | <part> | <what broke, sanitised> | continued: <what you did>` or `stopped: <why>`

Before you record, mirror or quote any diagnostic, sanitise it. As the Orchestrator, remove credentials, authorisation headers, sensitive URL components (query strings, tokens in a path), values in structured fields, private payloads and multiline payloads, and write `[removed]` where each value was. Keep the operation, the error class, the status code, the repo-relative path, the tool name and the remediation context, so the user can still fix the problem. If you are unsure whether a value can be separated safely, summarise the problem without quoting the original. The rule applies to the `Vault/Logs/problems.md` line, the message to the user when you stop, `BLOCKED` reasons, persona hand-backs you pass on, no-queue reports and the problem lines replayed at completion. Nothing checks this for you.

Log and carry on when the part can still be finished correctly without the broken thing. Log and stop ("If you have to stop") when it can't.

## If you have to stop

A STOP condition, a refusal, a premise that fails the re-test, or a decision only the user can make:

- Don't improvise, and don't start the next session. Tell the user plainly what stopped, sanitised as in "Reporting problems", and what you need from them (two options at most, with your pick). Mark the part's row `BLOCKED <DD/MM/YYYY> — <reason>` (and the README row and the mirror, where they exist).

## Queue empty

Every row is `DONE`: close the mirror list if there is one, tell the user the queue is finished with one line per part (PR number or output), show the lines in `Vault/Logs/problems.md` that carry this file's name, sanitised as in "Reporting problems" (or say there were none), delete this file, and don't launch anything.

Any row that is not `DONE` means the queue is not empty: go back to step 1, and keep this file and the mirror open.
