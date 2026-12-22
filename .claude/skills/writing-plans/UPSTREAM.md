# writing-plans — Upstream provenance

Maintainer-only. Moved here verbatim from `SKILL.md` on 19/11/2026 (plan 180) so it stops loading on every invocation; only comment delimiters were removed. In the moved text, "this header" means the comment block that sat at the top of `SKILL.md`; "below" and "this file" refer to `SKILL.md`. Read it before any resync.

## Moved 19/11/2026 (plan 180)

Source: https://github.com/obra/superpowers (superpowers plugin). Synced at upstream
v6.1.1 on 2026-07-06 (PR #133, straight replace). Vault adaptation (plan 025):
plan save path repointed to Vault/Plans/ (git-ignored), dead superpowers:* sub-skill
dependencies (using-git-worktrees, subagent-driven-development, executing-plans)
remapped to Orchestrator-dispatch language, depth-1 guard added directing routed
personas to return reviewer dispatch to the Orchestrator instead of dispatching it
themselves. Band-1 trim (F11, 06/08/2026): one prose length-calibration line added
after the Overview's second paragraph ("Length calibration (vault adaptation): …");
it calibrates prose only and must never weaken the No Placeholders repeat-the-code
rule. Vault adaptation (plan 127): negative routing clauses appended to the description,
pointing exploration at brainstorming and design interrogation at grill-me.
Partial cherry-pick from upstream v6.4.1 (5bf4e78) on 24/09/2026 (plan 134): the plan-header
Spec line, the Review Focus template section, Self-Review item 4, and the
review-before-execution handoff wording (remapped onto the vault's Orchestrator-dispatched /
Inline options). Deliberately not taken from v6.4.1: the removal of ## Remember, the
REQUIRED SUB-SKILL lines, the Subagent-driven / Native option names and the
docs/superpowers/plans/ path. The base stays v6.1.1 for everything else.
Vault adaptation (plan 142): one sentence added to the Global Constraints template after
its bracketed guidance, pointing steps that need a human approval moment at Sub-Agent
Runs and Permissions SOP § Auto mode and permissions.
Vault adaptation (plan 148): one sentence added to the Global Constraints template pointing
time figures at Vault/Rules/all-agents.md § Time Estimates & Status. The upstream "2-5 minutes" step line is
kept as step granularity, not a duration prediction.
Re-sync rule: carry these adaptations over any future upstream replace.

Vault adaptation (plan 177, 13/11/2026): "(recommended)" removed from the
Orchestrator-dispatched option under Execution Handoff, so neither option is
presented as the default. Carry over any future upstream replace.

Vault adaptation (plan 221, 10/12/2026): plans written with this skill no longer tell
workers to commit, matching Sub-Agent Architecture SOP § Parallel writers. Four lines in
`SKILL.md` changed. The Overview's line 12 now ends "No worker commits." instead of
"Frequent commits.", and the last bullet under Bite-Sized Task Granularity (line 59) is a
hand-back step rather than a "Commit" step. In the Task Structure template, Step 5
(lines 146-148) is now "Hand back": a note to leave changes in the working tree for the
Orchestrator replaces the upstream `git add` and commit block. The Remember bullet
(line 165) reads "DRY, YAGNI, TDD; no worker commits". Upstream keeps its commit step,
so re-apply all four after any future upstream replace.

Vault adaptation (plan 236, 11/12/2026): the Inline execution option (line 197) now says
who "this session" is: a routed persona, or the main session when every task is small
work (AGENTS.md § Identity). Re-apply after any future upstream replace.

## Upstream-text edits 11/12/2026 (plan 237, prompt audit)

Carry these over any resync:

- "**Every plan MUST start with this header:**" reads "**Start every plan with this header:**".
- The step-size line reads "(a few minutes of work for a person; this sets step size and is not a duration to write into the plan)" in place of "(2-5 minutes)"; this supersedes plan 148's note that kept "2-5 minutes".
- Review Focus (template line and Self-Review item 4): "The five…" becomes "Up to five…" / "up to five", so the count is a ceiling.
- Execution Handoff (plan 025 remap): "a fresh sub-agent per task" and "two-stage review" are replaced by dispatch sized and sent in waves per Sub-Agent Architecture SOP § Breaking work into todos, with review between tasks.
- The depth-1 guard no longer mentions "the reviewer sub-agents this skill mentions"; `plan-document-reviewer-prompt.md` is not referenced from `SKILL.md`; it is kept as upstream ships it (owner decision 11/12/2026).

## Vault adaptation 17/12/2026 (plan 282)

- Self-Review item 5 is a vault addition: it points to the plan checklist in `AGENTS.md` § Default Mode. Re-apply after any upstream replace.
