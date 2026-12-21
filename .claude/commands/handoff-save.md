---
description: "Writes a forward-looking pickup brief to Vault/Logs/Handoffs/ for resuming work in a new session."
argument-hint: "[optional pickup note]"
---

# /handoff-save

You are the Orchestrator. Writes a forward-looking handoff brief so the conversation can be picked up in a new session, on this machine or another one. Same machine: in the desktop app, the save offers a resume card; one click opens a new session that loads this exact handoff. In Orca it asks whether to open that session for you in a new tab. Other machine: vault syncs via Google Drive, so files under `Vault/Logs/Handoffs/` are reachable from any synced machine; paste the printed `/handoff-load` line there.

Use `/log-session` for retrospective (what happened). Use `/handoff-save` for prospective pickup (what to do next).

`handoff-save` is a command at `.claude/commands/handoff-save.md`, distinct from the vendored upstream `handoff` skill, which saves to the OS temp directory and is local-machine-only, not reachable from another synced machine. This command writes to `Vault/Logs/Handoffs/` instead, precisely to solve that limitation. See `handoff-load.md` for the read-side disambiguation.

## Rules
- Orchestrator owns all handoff writes. Never delegate.
- Save to: `Vault/Logs/Handoffs/YYYY/YYYY-MM-DD-HHMMSS-[slug].md` — slug is 2–4 word kebab-case summary of what the next session must do. Seconds prevent collisions on rapid re-saves.
- Append one index entry to `Vault/Logs/Handoffs/INDEX.md` (create file if missing — heading: `# Handoffs Index`). Corrections or supersessions are appended as a new line — never edited or inserted in place — so newest-=-last stays true.
- **Supersedes marker.** When the new handoff fully replaces one or more earlier entries (nothing in the older entry still needs loading), end the index line with `[supersedes: <stem>]`, or `[supersedes: <stem>, <stem>]` for several. List every fully replaced entry. A stem is the older entry's link target minus `YYYY/` and `.md`, e.g. `2026-10-04-193822-test-pickup`. The marker must be the last text on the line. Partial replacement gets no marker: describe it in the pickup hint instead. `/handoff-load` reads only this exact marker and ignores free-text "supersedes" wording.
- Use actual current date/time. Capture hostname and current git branch if available.
- If the user passes an argument, treat it as a **description of what the next session will focus on** and tailor the doc accordingly. Derive slug from it.
- Do not duplicate content already captured in other artifacts (PRDs, plans, ADRs, issues, commits, diffs). Reference them by path or URL instead.
- Redact sensitive info: API keys, passwords, PII, tokens, secrets.
- Include a **Suggested Skills** section pointing the next agent at skills it should invoke on pickup.

## Steps

1. Review current conversation. Extract: what was being done, what stopped it, single next concrete action, files open or mid-edit, unresolved questions.
2. Capture environment: hostname (`$env:COMPUTERNAME` Windows, `hostname` elsewhere), current git branch if in a repo, active plan file path if one exists.
3. Write handoff file using template below. Redact secrets. Reference — don't restate — existing artifacts.
4. Append index entry.
5. Confirm to user with absolute file path. On first successful save, remind once how to pick up: click the resume card (same machine, desktop app), answer yes to "Open a new session to continue?" (same machine, Orca), or paste the printed `/handoff-load` line in a new session on the other machine.
6. **Offer a resume session.** Always, card or no card, first print the paste line: `/handoff-load <path relative to the vault root>`. Cards get dismissed, and the relative form works on another synced machine. Then:

   **Soft-limit or queue handoff.** When this save answers a `SOFT LIMIT (200k) REACHED` message or a queue file's instruction, the fresh session is already approved, so start exactly one, with no question: desktop app → the call below with `initiation: "user_asked"` (starts at once, no card) in place of `"own_initiative"`; Orca host → skip the "Open a new session to continue?" question and run the launch; neither → the paste line already printed is the route. Never start a second session yourself, whatever the soft-limit message or queue file says.

   **Desktop app — resume card.** If `mcp__ccd_session__start_session` isn't loaded (it may be deferred, listed by name only), run one `ToolSearch` with `select:mcp__ccd_session__start_session`. Once loaded, call it once with:
   - `initiation`: `"own_initiative"`. This shows a card that the user starts with a click; nothing runs until they do. Not `"user_asked"` (starts at once) or `"offer"` (asks about the current task and holds the turn).
   - `title`: `Resume handoff: <slug>`. Keep it under 60 characters; truncate the slug to fit.
   - `prompt`: `/handoff-load <absolute path to the saved handoff file>`. Absolute, because the card only runs on this machine.
   - `context`: `"fresh"`.
   - `background`: two plain sentences, at least 80 characters in total. The first says this resumes a session saved with `/handoff-save`; the second names the handoff's Next Concrete Action.
   - `use_worktree`: `false`.

   Why `use_worktree: false`: a worktree session opens a fresh git worktree without the vault's git-ignored local memory and handoff logs.

   Card offered → stop here; no Orca launch. Call fails → print the notice below, then skip. Never retry, and never fail the save over it.

   **No-card notice (desktop app only).** If no card was offered (the tool is still absent after the `ToolSearch`, or the call failed) and `printenv CLAUDE_CODE_ENTRYPOINT` prints `claude-desktop`, print one line: `No resume card: <tool name> not found.` or `No resume card: <the error text>.` Then go on. Any other entrypoint → no notice: a plain terminal never has the tool, so the line would show on every save.

   **Orca — ask, then open a tab.** Tool still absent after the `ToolSearch` → check the host with exactly this command in the Bash tool, one call with nothing else in it:
   ```bash
   echo "TERM_PROGRAM=[${TERM_PROGRAM-}] ORCA_TERMINAL_HANDLE=[${ORCA_TERMINAL_HANDLE:+set}] ORCA_CLI_COMMAND=[${ORCA_CLI_COMMAND:+set}]"
   ```
   Orca host → ask one yes/no question (AskUserQuestion): "Open a new session to continue?" No or no answer → stop. It is an Orca host when the output shows `TERM_PROGRAM=[Orca]` with `ORCA_TERMINAL_HANDLE=[set]` (an Orca terminal), or `ORCA_CLI_COMMAND=[set]` (an Orca agent chat, which has no terminal handle; Orca sets this variable only in sessions it starts). Any other output, or the check is denied or fails → no question, no launch, no retry; the paste line is already printed.

   Never check the variables with one `printenv`: given two names it prints only the first on macOS and still exits 0, so an Orca session reads as a plain terminal. The Bash permission prompt for the check is expected.

   Yes → run the launch with the Bash tool. Fill in:
   - `<orca>`: `$ORCA_CLI_COMMAND` if set, else `orca`.
   - `<vault root>`: the vault root's absolute path, forward slashes.
   - `<rel>`: the saved file's path relative to the vault root, forward slashes.
   - `<slug>`: the handoff's slug.

   `orca agent launch` starts Claude Code the way Orca's own new-agent tab does, so Orca tracks the new tab as an agent. `--surface terminal` keeps it a terminal tab whatever the user's Chat | CLI setting, and `--focus` switches to it. The new tab starts in the vault root, so the relative path resolves (tested 21/12/2026 in an Orca terminal: a launch without `--worktree` started there, and `orca worktree show` resolves `path:<vault root>` to the same workspace; the chat-session path is untested). The `MSYS_NO_PATHCONV=1` prefix stops Git Bash on Windows rewriting the `/handoff-load …` prompt into a file path; it is harmless elsewhere.
   ```bash
   MSYS_NO_PATHCONV=1 <orca> agent launch --agent claude --surface terminal --worktree "path:<vault root>" --focus --prompt "/handoff-load <rel>" --json
   ```

   The launch worked when `result.prompt.outcome` is `journaled` or `handed-to-terminal`. Then name the tab, since `agent launch` takes no title: when `result.outcome.handle` is non-empty, run `<orca> terminal rename --terminal <result.outcome.handle> --title "Resume: <slug>" --json`. Empty handle → skip the rename, because without `--terminal` it renames the active tab. A failed rename is not reported.

   Reply lost (the error names an `operationId`) → re-issue the same command once with `--retry-launch <operationId>` added; never a second fresh launch. Any other failure (non-zero exit, an error, or another `prompt.outcome`) → say so in one line, skip. Never fail the save over it. The Bash permission prompts for the launch and rename are expected.
7. **Stop.** Once step 6 is done, end the turn, whichever path it took: card, Orca launch, no launch, or failure. Don't carry on with the conversation's task, start the handoff's Next Concrete Action, or take any further action; the work continues in the resumed session or wherever the paste line is run.

## Handoff Template

```markdown
---
date: YYYY-MM-DD
time: HH:MM
machine: [hostname]
project: [vault or repo name]
branch: [git branch, or "n/a"]
status: [in-progress | blocked | awaiting-input | phase-complete]
plan_file: [absolute path to active plan file, or "none"]
---

## Pickup Summary
[2–3 sentences: what this session was doing, where it stopped, why it's being handed off]

## Current State
[Concrete: files mid-edit, sub-agents that ran, what was last verified, what is in-flight vs done]

## Next Concrete Action
[Single next step. Specific enough to execute without re-deriving context. Name file, function, command.]

## Open Files / Artifacts
- [absolute path] — [why relevant]

## Referenced Artifacts
[PRDs, plans, ADRs, issues, commits, diffs — by path or URL. Do not restate their contents.]

## Open Questions / Blockers
[Awaiting user input, external resolution, or a decision. "None" if clean.]

## Suggested Skills
[Skills the next agent should invoke — e.g. `writing-plans`, `verification-before-completion`, `code-quality-review`. One line each with why.]

## Relevant Memory / Refs
[Pointers to Vault/Memory/ files, SOPs, prior session logs, repos in Resources/Git/ the picking-up session should read first]
```

## Index Entry Format

Append to `Vault/Logs/Handoffs/INDEX.md`:

```
- [YYYY-MM-DD HH:MM — slug](YYYY/YYYY-MM-DD-HHMMSS-slug.md) — [status] — [one-line pickup hint]
```

With the optional supersedes marker (full replacement only):

```
- [2026-10-04 21:05 — marker-test](2026/2026-10-04-210512-marker-test.md) — awaiting-input — confirm the load skips both test-pickup entries [supersedes: 2026-10-04-193822-test-pickup, 2026-10-04-201030-test-pickup]
```

## Resuming the Handoff

On first successful save, tell user once how to resume from "Next Concrete Action":
- **Same machine** — click the resume card under the save message (desktop app). In Orca, answer yes to "Open a new session to continue?" and it opens in a new tab. Any other terminal: paste the printed `/handoff-load` line into a new session.
- **Other machine** — paste the printed `/handoff-load <relative path>` line into a new session, or run `/handoff-load` for the newest (or `/handoff-load <slug-fragment>`).

If no index exists there yet (fresh machine, Drive sync hasn't caught up), `/handoff-load` falls back to a directory listing, and — as a last resort — paste the absolute file path into a new session and Claude will `Read` it directly.
