# Research briefs

This folder holds the research briefs written before a role is built as a persona. The table says what became of each one. `active` means a persona in `.claude/agents/` is built from the brief. `folded` means the role has no persona of its own and its work now runs inside the named persona or skill. `candidate` means the brief was written but the role was never hired or folded anywhere, and `unknown` means no evidence was found either way.

| Brief | Status | Lives now | Evidence |
|-------|--------|-----------|----------|
| `legal-compliance-writer-brief.md` | folded | `.claude/skills/legal-copy/SKILL.md` | Retired 18/12/2026 into the `legal-copy` skill (plan 305) |
| `qa-compliance-reviewer-brief.md` | active | `.claude/agents/qa-compliance-reviewer.md` | Basis section |
| `senior-adviser-brief.md` | active | `.claude/agents/senior-adviser.md` | Basis section |
| `seo-specialist-brief.md` | folded | `.claude/skills/seo/SKILL.md` | Retired 18/12/2026 into the `seo` skill (plan 305) |

Keeping this current: add or change a row when a brief is added, a persona is hired or retired, or a role is folded into a skill.

Archived on 22/12/2026: 23 briefs for retired roles and one old skill draft, none of them named by any tracked file outside this folder. The two folded briefs above stayed because the `legal-copy` skill and `Resources/Git/INDEX.md` still point to them. The archived files are in git history before that day's CHANGELOG entry; `Vault/Archive/` is git-ignored, so a clone has no local copy unless it made one.
