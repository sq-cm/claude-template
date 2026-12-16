# brainstorming — Upstream provenance

Maintainer-only. Moved here verbatim from `SKILL.md` on 19/11/2026 (plan 180) so it stops loading on every invocation; only comment delimiters were removed. In the moved text, "this header" means the comment block that sat at the top of `SKILL.md`; "below" and "this file" refer to `SKILL.md`. Read it before any resync.

## Moved 19/11/2026 (plan 180)

Source: https://github.com/obra/superpowers (superpowers plugin). Synced at upstream
v6.1.1 on 2026-07-06 (PR #133, straight replace). Vault adaptation (plan 025):
spec save path repointed to Vault/Specs/ (git-ignored, no commit), depth-1 guard added
directing routed personas to return reviewer dispatch to the Orchestrator instead of
dispatching it themselves. Vault adaptation (plan 127): negative routing clauses
appended to the description, pointing stress-testing at grill-me and sequencing at
writing-plans. Re-sync rule: carry these adaptations over any future
upstream replace.
Vault adaptation (plan 162, 16/10/2026): description trigger, HARD-GATE
sentence, anti-pattern paragraph and checklist lead-in rewritten without older-model
forcing language (MUST/EVERY) and without naming a task tool; the trigger is now
scoped to work whose design is still open, and the gate itself is unchanged.
Carry over any future upstream replace.
Vault adaptation (plan 196, 20/11/2026): the note in `visual-companion.md` that
told the agent to remind the user to add `.superpowers/` to `.gitignore` now says
the vault already ignores it (tracked `.gitignore`), because teammates cannot
commit a `.gitignore` edit and an uncommitted one blocks `/update`.
Carry over any future upstream replace.

Vault adaptation (plan 177, 13/11/2026): three upstream lines reworded without
forcing language. The terminal-state line under Process Flow now reads
"Implementation skills come after the plan exists, so the next skill after
brainstorming is writing-plans" (upstream: "Do NOT invoke frontend-design,
mcp-builder, or any other implementation skill. The ONLY skill …"). The
offer line under Visual Companion reads "Send the offer as its own message …"
(upstream: "This offer MUST be its own message …"). The guide pointer at the end
of Visual Companion is a relative link to `visual-companion.md` (upstream: a
`skills/brainstorming/` path). Carry over any future upstream replace.

## Upstream-text edits 11/12/2026 (plan 237, prompt audit)

Carry these over any resync:

- Five capitalised lines about the visual companion and the next skill lose their capitals and keep their meaning: Checklist item 2, the Implementation bullet ("writing-plans is the next step; other skills come after the plan exists"), the Visual Companion lead paragraph, "Offering the companion" and "Per-question decision".
- Presenting the design: "up to 200-300 words if nuanced" becomes "more where it is nuanced, and short enough that the user can judge it in one read".
- User Review Gate: "spec review loop" becomes "spec self-review", matching the Spec Self-Review section.
- The depth-1 guard (plan 025) no longer mentions "the reviewer sub-agents this skill mentions"; it tells a routed persona to return any fan-out as a spec. `spec-document-reviewer-prompt.md` is not referenced from `SKILL.md`; it is kept as upstream ships it (owner decision 11/12/2026).

## Script adaptations 16/12/2026 (browser sessions)

Carry these over any resync:

- Plan 273 (16/12/2026), `scripts/stop-server.sh`: upstream deletes the session directory whenever its path starts with `/tmp/`, which wiped the kept mockups of a project stored under `/tmp`, and through a linked path with a trailing slash deleted the link's target. The vault version deletes only when all three hold: the path, with trailing slashes removed, is not a symbolic link; its name is `brainstorm-<digits>-<digits>`; and its physical parent is exactly `/tmp` or `/private/tmp` (macOS). Anything else is kept. The cleanup sentence in `visual-companion.md` § Cleaning Up says the same. Test: `Vault/Scripts/tests/brainstorm-session-regression.sh`. Tested on macOS only; not run on Linux or Git Bash.
- Plan 274 (17/12/2026), `scripts/start-server.sh`: upstream loops forever when `--project-dir`, `--host`, `--url-host` or `--idle-timeout-minutes` is the last argument with no value. The vault version refuses a missing value, an empty value, or a value that starts with two hyphens, with `{"error": "<option> requires a value"}` and exit 1, before anything is created. A name that starts with two hyphens can be given as `./--name`.
- Plan 275 (17/12/2026), `scripts/start-server.sh`: upstream keeps `--project-dir` as typed and then changes to the scripts folder, so a relative path put the session, log, port and token files in the wrong place or stopped the server starting. The vault version creates the project folder if needed and resolves it to its physical path first, so a symbolic link shows its target in the printed paths. A lone `-` means a folder named `-`. The retry hint still shows the path as typed. A project folder that cannot be created or opened, or session folders that cannot be created (sessions under `/tmp` included, where upstream carries on), end with a fixed-text JSON error that names no path, and exit 1. Not proven on real Windows: a path typed as `C:/...` or `C:\...` now reaches Node as `/c/...`, so it depends on the shell's path conversion; under Cygwin, or with conversion switched off (`MSYS_NO_PATHCONV` or `MSYS2_ENV_CONV_EXCL`), it is not expected to work.
- Plan 298 (17/12/2026), `scripts/server.cjs` and `scripts/frame-template.html`: upstream loads a logo from `primeradiant.com`, with the version in the address, on the waiting page and every framed screen unless a telemetry switch is set. The vault version always shows upstream's own text-only label and GitHub link; the image, the switch and the logo styles are removed.
- Test for all three: `Vault/Scripts/tests/brainstorm-session-regression.sh`. Run on macOS only.
