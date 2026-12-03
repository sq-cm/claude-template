# story-bible-builder — Upstream provenance

Maintainer-only. Moved here verbatim from `SKILL.md` on 13/11/2026 (plan 177) so it stops loading on every invocation; only comment delimiters were removed. Read it before folding a future upstream drop.

## Moved 13/11/2026 (plan 177)

> **Version:** studio 3.0 build; upstream drop 2 deltas folded 04/08/2026 (upstream body unchanged since the prior drop — fold is rename sweep only: `cinema-worldbuilder-pro` → `cinema-director`, `character-builder` added as a companion skill). **Studio delta since:** the retired Seedance block names used in the director-handoff guidance (Sound Bed, Subject Lock, World Plate, Cross-Frame Rules) were retargeted to the drop-3 16-slot spine on 19/08/2026 — a studio divergence from the current upstream base, declared per-locus in the SWEEPS block below.

STUDIO-LOCAL SWEEPS: retired-block-name retarget, 19/08/2026. Upstream story-bible-builder still names the pre-drop-3 Seedance blocks (Sound Bed, Subject Lock, World Plate, Cross-Frame Rules); the studio's `cinema-director` has flipped to the upstream drop-3 16-slot spine, where those blocks no longer exist under those names. This is a studio divergence from the current upstream base, not an upstream fold — declared collectively here so a drop-4 diff can reverse or re-apply it mechanically. The doctrine is untouched: every quoted descriptor must still paste verbatim into its target slot. Only the target names change.
     Mapping, lane-scoped to the narrative Seedance lane (`seedance-commercial-director` retains Subject Lock natively as legacy commercial grammar — the term is retired in this lane, not corpus-wide):
       - Survive under a new name — Sound Bed → `cinema-director` § SLOT 15 — AUDIO.
       - Reshaped, not renamed — Subject Lock was merged into § SLOT 5 — ASSETS, one line per asset carrying permanent identity, THIS SCENE action and a fidelity assertion; movement and stillness descriptors now land inside that single line rather than in a standalone block.
       - No longer standalone — World Plate folded into the § SLOT 5 — ASSETS location asset line (`@x_plate = the location — ...`), with grade selection sitting in § SLOT 10 — LIGHT & COLOUR.
       - Inverted — Cross-Frame Rules became § SLOT 16 — LOCKS, restated as a positive ordered chain of what holds rather than a list of prohibitions.
     Loci, named by enclosing section (never by line number): four of the five director-handoff bullets (voice, movement/stillness, aesthetic era, ensemble dynamics — the production-rules bullet names no retired block and is unchanged) and the closing paste-verbatim paragraph under § TWO WAYS THE BIBLE GETS USED / Mode 2 - Context source for a video prompt director skill; the bible-feeds-the-director mapping item under § THE BUILD FLOW / Step 7, "Paired-with-director-skill mode"; and the Speech/Movement/Stillness feeder bullets under `references/character-section-format.md` § Rules, rule 1 (wrapped in that file).

Vault adaptation (plan 177, 13/11/2026): the save line in the "Ship the file" step
under § THE BUILD FLOW / Step 7 saves to the active chat's `outputs/` folder, else
`Notes/`, or the project's `02 Working/` folder when the user names a project, never
`03 Deliverables/` (upstream: `/mnt/user-data/outputs/[working-title-slug].md`).
Carry over any future upstream drop.

Vault adaptation (plan 179, 17/11/2026): the fallback save folder in the
"Ship the file" step is `Inbox/` (was `Notes/`), after the vault renamed its root
`Notes/` folder. Carry over any future upstream drop.
