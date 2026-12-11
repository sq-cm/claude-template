# find-skills — Upstream provenance

Maintainer-only. Moved here verbatim from `SKILL.md` on 19/11/2026 (plan 180) so it stops loading on every invocation; only comment delimiters were removed. In the moved text, "this header" means the comment block that sat at the top of `SKILL.md`; "below" and "this file" refer to `SKILL.md`. Read it before any resync.

## Moved 19/11/2026 (plan 180)

Source: https://github.com/vercel-labs/skills (skills/find-skills). Synced at upstream
commit ceea008 on 06/07/2026 (straight copy). Vault adaptation: "Vault note" block
added below — installs into this template's .claude/skills/ are maintainer decisions
and prompt for confirmation by design; discovery/search steps unchanged.
Resynced to upstream 773fb2c on 24/09/2026 (plan 135): upstream's only change on this path
removed the npx skills check key-command line.
Re-sync rule: carry the Vault note over any future upstream replace.
Second adaptation (drift-audit F19): description narrowed to explicit skill-ecosystem
requests so discovery doesn't compete with grill-me intake.

Vault adaptation (plan 177, 13/11/2026): the "Use this skill when the user:" bullet
list under When to Use This Skill is replaced by one sentence limiting the skill to
explicit find, search or install requests, matching the narrowed description;
ordinary "how do I do X" requests go through normal intake.
Carry over any future upstream replace.

## Upstream-text edits 11/12/2026 (plan 237, prompt audit)

Carry these over any resync:

- Step 1 lead line reads "From the user's request, identify:" (upstream: "When a user asks for help with something, identify:"), and the Step 3 examples are explicit find/install requests instead of "how do I…" questions, matching the narrowed When to Use line.
- Step 5's "Example response:" block and the "Example:" block under When No Skills Are Found are removed; the numbered lists above them stay.
- Step 6 shows the install command with an optional `-g`, asks the user which level they want, and never passes `-y` (upstream: `npx skills add <owner/repo@skill> -g -y`), matching the Vault note.
- "Common Skill Categories" and the first two search tips are removed; the third tip survives as "## Popular sources".
