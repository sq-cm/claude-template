# Video prompt

Writes the prompt for one video shot or clip.

## Pick the skill

Choose by what the shot needs, matched against each skill's own description of when to use it.

| The shot needs | Skill |
|---|---|
| Seedance 2.0 or 2.5: narrative, commercial or product ad, dialogue, lipsync to a music track, or extending a clip | `shotcaller` |
| A multi-shot sequence in one MAGI-2 generation | `magicut` |
| A VFX-heavy, story-specific clip up to 45 seconds on Happy Wan | `happydirector` |
| The movement from a reference video put on new characters in a new world (Genjutsu motion transfer) | `motiondojo` |
| A stylised or animated look (cartoon, manga, claymation, low-poly and the like), or English and Chinese JSON output | `seedance-bilingual-director` |

- The user named a model → use its skill.
- A photoreal shot on Seedance with no other need → `shotcaller`.
- The shot fits more than one row → ask once, in one line, and say which you would pick.

## Steps

1. **Read the shot spec** if the production has one. With no spec and more than one shot planned, write one first (`playbooks/world-bible.md`, workflow 4).
2. **In a production, run the continuity check** (`playbooks/continuity-check.md`) before writing the prompt. A failed check stops the shot.
3. **Load the chosen skill and follow it**, including its own steps for the target version, reference tags and the pre-prompt check. For `shotcaller`, ask the Seedance version once if the user hasn't said: 2.0 takes 9 image references and 15 seconds, 2.5 takes 50 and 30 seconds.
4. **Runtime is never a default.** It comes from the shot spec or the user.
5. **Give the prompt to the user to run**, with the references to attach listed in order.
6. **A render that came back wrong** goes to `playbooks/continuity-check.md`, "A render that came back wrong".

## Batches

A sequence can be split one helper per shot, in parallel, once every shot has passed its continuity check and the user has approved its pre-prompt check. Extensions of one clip run in order, because each needs the render before it.
