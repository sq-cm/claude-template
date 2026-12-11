# improve — Upstream provenance

Maintainer-only. Moved here verbatim from `SKILL.md` on 19/11/2026 (plan 180) so it stops loading on every invocation; only comment delimiters were removed. In the moved text, "this header" means the comment block that sat at the top of `SKILL.md`; "below" and "this file" refer to `SKILL.md`. Read it before any resync.

## Moved 19/11/2026 (plan 180)

Source: https://github.com/shadcn/improve (MIT). Synced against upstream commit `03369ee`
(2026-06-15) on 05/07/2026 — verified to include the secret-leakage hardening, the --issues
public-repo visibility check, the Hard Rule 1 plans/ vs advisor-plans/ fix, and stale-ADR
flagging. Vault adaptation: the over-engineering sub-lens in references/audit-playbook.md
(from the ponytail decision-ladder adoption) is local, not upstream. Vault adaptation: plan
output for THIS vault is repointed `plans/` → `Vault/Plans/` in this file,
`references/plan-template.md`, and `references/closing-the-loop.md` (vault root rule — no
new root-level folders); the `plans/`-in-repo-root + `advisor-plans/` fallback is retained
for external audited repos. Vault adaptation: the optional judge-panel mode — the `panel`
invocation bullet, one Phase 3 sentence, and references/panel-mode.md — is local, not upstream.
Vault adaptation (13/11/2026, plan 177): upstream's `execute <plan>` mode is removed — its
invocation bullet, the Hard Rules 1, 2 and 5 references, and the `execute` section of
references/closing-the-loop.md — because AGENTS.md § Orchestrator-Only Operations allows
`improve` read-only sub-agents only. Re-strip it on any resync.

## Vault adaptation 03/12/2026 (plan 204)

Re-apply on any resync:
1. `SKILL.md` Phase 2: the audit fans out to `general-purpose` agents; Explore only locates files beforehand. `references/panel-mode.md` §2 says "generic general-purpose agents" to match.
2. `SKILL.md` subagent brief list: two added bullets — the verbatim read-only line (behavioural, not config-enforced) and, for this vault, the Sub-Agent Architecture SOP § Dispatch brief fields.
3. `reconcile` (`SKILL.md` bullet, `references/closing-the-loop.md`): grep the index's status rows; open only TODO, IN PROGRESS, BLOCKED and not-yet-reconcile-verified DONE plans (a section-level `reconcile-verified on <short SHA>` mark covers its rows; at most 10 unmarked DONE plans per run, newest first, the rest reported as unverified); any other status (MERGED, SHIPPED, PARKED, DEFERRED) is closed, skipped and counted; drift check per plan's own `Planned at` SHA and Scope paths.
4. Locale, this vault: plan and report prose en-AU with DD/MM/YYYY (`SKILL.md` Phase 4; `references/plan-template.md` date placeholders); file-name prefixes unchanged.
5. `Vault/Plans/` is git-ignored, so plans are the local record, not a backup, and this vault's plans are never published with `--issues` (`SKILL.md` Phase 4 and `--issues` bullet; `references/closing-the-loop.md` DONE bullet and `--issues` preflight).

Vault adaptation (plan 221, 10/12/2026): the Git workflow commit bullet in
`references/plan-template.md` (line 101) now depends on who dispatched the executor. One
dispatched by this vault's Orchestrator runs no git command that writes, and the
Orchestrator branches, stages by name and commits once per plan step (Sub-Agent
Architecture SOP § Parallel writers). Any other executor still commits per step or per
logical unit, so audits of external repos are unchanged. Upstream's line reads "Commit per
step or per logical unit". Carry this over any future upstream replace.

## Upstream-text edits 11/12/2026 (plan 237, prompt audit)

Carry these over any resync:

- `SKILL.md` fan-out line: subagents fan out when each category has enough code to repay a sub-agent's start-up reading; on a small repo or a single-category focus the advisor audits directly (upstream: "For repos of any real size, fan out…").
- `SKILL.md` effort table: the "Breadth" row is removed. Its values were Explore-agent thoroughness levels, and plan 204 moved the audit to `general-purpose` agents.
- `references/closing-the-loop.md` line 5 states the rule in the present tense ("**The advisor never edits source code**, in these flows as in the rest of the skill.") instead of "The founding rule survives unchanged".

Local wording (not upstream): `references/plan-template.md` CHANGELOG line says an executor dispatched by this vault's Orchestrator writes the entry in its hand-back for the Orchestrator to commit; any other executor adds it as a commit.
