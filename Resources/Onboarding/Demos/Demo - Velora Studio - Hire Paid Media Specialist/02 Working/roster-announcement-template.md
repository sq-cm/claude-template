# New Hire Announcement — Reed, Paid Media Specialist
**Announced by:** the Orchestrator
**Date:** *(fill in)*

---

## Announcement

The team has a new member.

**Reed** joins as our **Paid Media Specialist**. They cover: *(fill in 2–3 scope bullets from the persona's Expertise Areas)*.

Routing: any request for paid search, paid social, campaign setup, budget management, or ad performance should go to **@Reed**.

---

## Roster Update

Draft roster update for Reed. In this demo it stays in this file and the live `Vault/Memory/theme-name-map.md` is left alone (a real hire applies it there through `/hire`):

| Role Token | Current Name | Role | File |
|---|---|---|---|
| `@{PaidMediaSpecialist}` | Reed | Paid Media Specialist | .claude/agents/paid-media-specialist.md |

*(Name-map entry: `PaidMediaSpecialist: Reed`. File-path table row: the row above. A real hire adds both to `Vault/Memory/theme-name-map.md`, and that is not the only file: see the checklist below. Root `AGENTS.md`'s `## Theme & Roster` section just points to the name map and never changes per-hire.)*

Simulated touchpoint checklist. A real hire walks these in `/hire` Step 4; this demo changes none of them:

- [ ] `Vault/Memory/theme-name-map.md`: the name-map entry and the file-path table row
- [ ] `Resources/Learn/index.html`: a complete `TEAM` record, the `FAMILY_MAP` entry, the roster totals and `LAST_SYNCED`
- [ ] `README.md`: the roster table row and the team-member count
- [ ] `Vault/Scripts/validate.sh`: `TRIPWIRE_AGENT_COUNT` and the model and effort counters for the persona's tier
- [ ] `bash Vault/Scripts/validate.sh` run before the commit, and again after it

---

## Next steps

- [ ] Persona file saved to `02 Working/paid-media-specialist.md` in the copy (a real hire saves to `.claude/agents/` through `/hire`)
- [ ] Name-map entry and file-path table row drafted above (a real hire adds them to `Vault/Memory/theme-name-map.md` through `/hire`)
- [ ] Orchestrator announcement logged (this file)
- [ ] First task routed: Velora Studio paid media campaign
