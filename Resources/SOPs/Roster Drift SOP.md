# SOP — Roster Drift Check

**Purpose:** Ensure the two sources of team roster truth stay in sync: `Vault/Memory/theme-name-map.md` and the `.claude/agents/` files on disk.
**Audience:** Orchestrator. Run before any hire, fire, or theme-swap operation. Those operations run in a maintainer copy only (any copy whose push URL isn't `no_push`).
**Status:** Active. Owned by the Orchestrator.

---

## The Two Sources of Truth

| Source | What it governs |
|--------|----------------|
| `Vault/Memory/theme-name-map.md` | Canonical role list. Contains both the role → name YAML and the role → file-path table. Source of truth for token resolution. |
| `.claude/agents/[role].md` files | Actual persona files on disk |

Root `AGENTS.md`'s `## Theme & Roster` section is pointer-only; it defers entirely to `theme-name-map.md` and is not a separate source of truth.

Drift = the two sources disagree.

### Adjunct — Learn guide `TEAM` array (per-hire touchpoint)

`Resources/Learn/index.html` carries four roster surfaces, and every hire and fire must update all of them: the `TEAM` JS array, with a complete record per team member (`name`, `role`, `token`, `core`, `tags`, `desc`, `prompt`, `expertise`, `constraints`); `FAMILY_MAP`, where the member's token points to an existing `FAMILIES` key (a member with no entry stops the page from loading); the displayed roster totals, both the specialist count and the full-roster count that includes the Orchestrator; and the `LAST_SYNCED` stamp. `README.md`'s roster table row and team-member count change with them.

The four checks below cover none of these. `validate.sh` checks only the README team-member count and the `LAST_SYNCED` stamp, so `/hire` Step 4 and manual hires alike must update the rest by hand and run `bash Vault/Scripts/validate.sh` before committing. The stamp is compared with the author date of the last commit that touched the page: set it to the planned commit date, expect that one warning until the commit exists, and re-run the validator afterwards to see it gone.

### Adjunct: `TRIPWIRE_AGENT_COUNT` (per-roster-change touchpoint)

`Vault/Scripts/validate.sh`'s `TRIPWIRE_AGENT_COUNT` constant must match the live count of `.claude/agents/*.md` files. It is not covered by the four checks below: any hire, fire, or roster trim must update it by hand, or the validator hard-fails on the live-count mismatch. Never soften or remove the check itself; it is the roster-drift tripwire, and documenting the constant is the fix, not disabling it.

A hire or fire also moves the model-pin and effort counters beside it: `FABLE_PIN_COUNT` or `OPUS55_PIN_COUNT`, and `XHIGH_EFFORT_COUNT`, `HIGH_EFFORT_COUNT` or `MEDIUM_EFFORT_COUNT`, by the persona's tier. `/hire` Step 4 says which.

---

## When to run

- Before hiring a new team member
- Before firing or archiving a team member
- Before applying or reverting a naming theme
- Whenever a discrepancy is suspected

The check itself only reads, so it runs anywhere. A hire, fire, archive or theme change, manual or by command, must not run on a teammate clone (push URL `no_push`): it edits tracked files the clone can't commit, and the clone's updates stop. Send it to the maintainer instead.

---

## Checklist

Run these checks in order. Stop and resolve any failure before proceeding with the triggering operation.

### Check 1 — theme-name-map.md file-path table ↔ .claude/agents/ files

For every row in the file-path table in `theme-name-map.md`:
- [ ] Corresponding `.claude/agents/[role].md` file exists at the path the table specifies
- [ ] Filename and path on disk match the table row exactly (does not check file contents — that is Check 2)

### Check 2 — .claude/agents/ files ↔ theme-name-map.md

For every `.claude/agents/[role].md` file:
- [ ] A matching role token exists in `theme-name-map.md` (YAML name map AND file-path table)
- [ ] The mapped name matches the `# [Name]` heading in the persona file

### Check 3 — theme-name-map.md internal consistency

Within `theme-name-map.md`:
- [ ] Every role token in the YAML name map appears in the file-path table (except `Orchestrator`, which has no agent file by design, and `Studio`, which is a studio-name constant, not a role)
- [ ] Every role token in the file-path table appears in the YAML name map
- [ ] Role token spelling matches exactly between the two

### Check 4 — No orphans

- [ ] No `.claude/agents/` files exist without a matching row in `theme-name-map.md`'s file-path table
- [ ] No file-path table row references a file that does not exist

---

## Resolving Drift

| Drift type | Resolution |
|------------|------------|
| File exists, theme-name-map.md file-path row missing | Add row to the file-path table in `theme-name-map.md` |
| theme-name-map.md file-path row exists, file missing | Investigate — file may be deleted or moved; restore or remove row |
| YAML name map entry missing for a role that has a file-path row | Add entry with correct role token and current name |
| Name mismatch between YAML name map and persona file `# [Name]` heading | Correct the map entry (the persona file heading is canonical) |

After resolving, re-run all four checks before proceeding.

---

## Logging

No log entry required for a clean check. If drift is found and resolved, append a dated entry to `Vault/Memory/roster-drift-log.md` (create the file on first run) with: date, what was corrected, and the triggering operation. Then write a session note to `Vault/Memory/Sessions/` so `/memory-reconcile` folds a one-line pointer to this log under `## System logs` in `context.md` — never edit `context.md` or `MEMORY.md` directly (see the [Memory Protocol SOP](Memory%20Protocol%20SOP.md)).
