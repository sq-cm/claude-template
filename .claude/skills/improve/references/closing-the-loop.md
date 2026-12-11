# Closing the Loop — reconcile, issues

The advisor's job doesn't end at the plan. This file covers the two follow-through flows: keeping the plan backlog alive (`reconcile`) and publishing plans where work gets picked up (`--issues`).

**The advisor never edits source code**, in these flows as in the rest of the skill.

---

## `reconcile` — keep `Vault/Plans/` alive

Process what happened since the last session. Start from the index's status rows: grep them out of `Vault/Plans/README.md` rather than reading the whole file (it runs to hundreds of KB). Open a plan file only when its row is TODO, IN PROGRESS or BLOCKED, or DONE and not yet marked reconcile-verified in the index. A section-level mark covers every row in that section. Open at most 10 unmarked DONE plans per run, newest plan number first, and list the rest in the final report as still unverified. Skip DONE plans already marked reconcile-verified, and REJECTED plans. Any other status (e.g. MERGED, SHIPPED, PARKED, DEFERRED) is closed: skip those rows and count them in the final report. For each plan you open, the drift check uses that plan's own `Planned at` SHA and Scope paths. Then per status:

- **DONE** — spot-check that the done criteria still hold on the current HEAD (cheap ones only). Mark it reconcile-verified in the index: a row or section is verified when it carries `reconcile-verified on <short SHA>`. Don't delete plan files — they're the record (in this vault, the only one: `Vault/Plans/` is git-ignored, so it is local, not a backup).
- **BLOCKED** — read the reason. Investigate the underlying obstacle in the codebase. Either rewrite the plan around it (new number if the approach changed fundamentally, in-place refresh otherwise) or mark REJECTED with one line of rationale.
- **IN PROGRESS** (stale) — flag it to the user; whoever was executing it probably stalled mid-run.
- **TODO** — run the drift check. If drifted: re-verify the finding still exists (it may have been fixed in passing), then refresh the "Current state" excerpts and `Planned at` SHA. If the finding is gone, mark REJECTED ("fixed independently").

Finish with a short report: what's verified done, what was refreshed, what's rejected, and what's executable right now.

---

## `--issues` — publish plans as GitHub issues

Modifier on any planning invocation (`/improve --issues`, `/improve security --issues`). The flag is the user's authorization to create issues — never create them without it.

1. Preflight: the audited repo is not this vault (its git-ignored plans are never published, user decision 03/12/2026), `gh auth status` succeeds, and the repo has a GitHub remote. If any fails, write the plan files as normal and say why issues were skipped.
2. Visibility check: `gh repo view --json visibility`. If the repo is **public**, warn the user that issues are publicly visible and get explicit confirmation before publishing any plan that describes a security vulnerability, credential location, or other sensitive finding.
3. Show the list of titles about to become issues; confirm once if interactive.
4. Per plan: `gh issue create --title "<plan title>" --body-file <plan file>`. Labels: `improve` plus the category — apply only if the labels exist or can be created without erroring; skip labels rather than fail.
5. Record each issue URL in the plan's Status block (`- **Issue**: <url>`) and the index.

The plan file remains the source of truth; the issue is distribution. The self-containment rule pays off here — the issue body needs no edits to make sense to whoever (or whatever) picks it up.
