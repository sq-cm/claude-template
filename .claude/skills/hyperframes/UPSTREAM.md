# hyperframes — Upstream provenance

Maintainer-only. Moved here verbatim from `SKILL.md` on 13/11/2026 (plan 177) so it stops loading on every invocation; only comment delimiters were removed. Read it before any resync.

## Moved 13/11/2026 (plan 177)

Source: https://github.com/heygen-com/hyperframes (vendored). Frozen at upstream commit `8fcbb63`;
vendoring record: Vault/Memory/Notes/2026-07/2026-07-05-phase3-shortlist-execution.md (Odin
recommendation, adopted — do not re-litigate without demonstrated need).
Upstream restructured in 2026-07 (monolith split into modular skills; `skills/gsap` removed) and is
NO LONGER TRACKED — refresh attempts exceed the >60% rewrite threshold (plan 024, STOPPED).
Upstream-layout pointers in this skill (`packages/shader-transitions/`, `registry/blocks/`,
`skills/gsap`) describe the pre-restructure layout; `skills/gsap` no longer exists upstream. Runtime
surface is npm (`hyperframes`, `@hyperframes/shader-transitions`), verified publishing at v0.7.60,
2026-07-17.
Divergence annotated 17/07/2026 (plan 036).

## Upstream-text edits 13/11/2026 (plan 177, prompt audit)

Carry these over any resync:

- `SKILL.md` step 4 (exits): exits with `gsap.to()` only on the final scene or a single-scene composition; in multi-scene work the transition is the exit.
- `SKILL.md` GSAP closer: the pointer to upstream `skills/gsap` is replaced, because upstream removed that skill.
- `references/typography.md`: the four font rules lose their accusatory asides ("You do this constantly", "You will try to use 14px"); the rules themselves are unchanged.

## Local wording change 19/11/2026 (plan 180)

`SKILL.md` § Scene Transitions (three lines) lost its capital-letter emphasis words (MUST, ALL, ALWAYS, IN, NEVER, NO), and its lead sentence now reads "Breaking any one of them gives a broken composition" where it read "Violating any one of them is a broken composition"; the rules themselves are unchanged. This is a local edit to the frozen copy, not an upstream change. Carry it over any resync.

## Upstream-text edits 11/12/2026 (plan 237, prompt-audit fixes)

Carry these over any resync. Each brings an upstream reference into line with `SKILL.md` or the vault rules, or drops pressure wording; none changes a technique.

- `references/transcript-guide.md`: retry step, model decision tree and "If No Transcript Exists" default to `small` / `medium`, not `small.en` / `medium.en`; `.en` only when the user has said the audio is English (the `hyperframes-media` Language Rule).
- `references/motion-principles.md`: the Resolve phase and the hard-kill rule no longer imply an exit on every element (exits only on the final scene or a single-scene composition); the dated origin note is reworded without the date and builds, and the closing "don't summarize or shorten" editor's note is removed.
- `references/transitions.md`: rule 1 allows an intentional hard cut on the beat, as `SKILL.md` § Scene Transitions does; rules 3-4 and the lead line lose their capital-letter emphasis.
- `references/text-effects.md`, `beat-direction.md:18`, `techniques.md:11`, `prompt-expansion.md`: the `animate-text` catalog is kept as an effect-name vocabulary only; install steps, `.agents/` paths, `STORYBOARD.md` and sub-agent wording are removed (the skill is not installed here, and personas do not dispatch). The "When you don't need the upstream skill" heading becomes "Simple text animations". Dropped with the install text: upstream's reason for not vendoring the catalog (Pixel Point's `animate-text` declared no licence, so its files are not copied here).
- `references/prompt-expansion.md`: the two "never pass-through" / "Do not skip" lines become one, "Expand every prompt, however detailed", and the single-scene and trivial-edit exceptions move to line 3.
- `references/video-composition.md`, `prompt-expansion.md`: decoratives dress requested content; new scenes or content elements are proposed, not added (`SKILL.md` "Build what was asked").
- `patterns.md`: the `tl.set({}, {}, 6)` duration sentinel is removed from the text-behind-subject example (`SKILL.md`: duration comes from `data-duration`; no empty tweens). Not render-tested.
- `references/dynamic-techniques.md`: the false "SKILL.md told you to read this" opener, the "MUST ... not optional" on audio-reactive captions, and the karaoke-baseline line that repeated the Highlight intensity bullet are removed.
- `references/transitions/css-destruction.md`: the Page Burn summary no longer describes falling debris.
- `references/techniques.md`: the HTML-in-Canvas pointer lists the recipes the file holds, without a line count.
- `references/typography.md`: "You know these rules but you violate them. Stop." removed.
- `references/design-picker.md`: the font-discovery instruction loses its capitals and "not optional", and the font count is dropped; the Google Fonts metadata download step stays.
- `SKILL.md`: `<HARD-GATE>` wrapper removed from the visual-identity check; capitals dropped on the `.scene-content` layout rule; "Always read" on three references becomes "Read for any new composition or scene"; the Scene Transitions entrance rule points to `fromTo()` inside `.clip` scenes and sub-compositions.

Local wording (not upstream): `SKILL.md` GSAP closer (plan 177's replacement) is cut to "GSAP patterns and effects are not vendored in this skill." Provenance moved here: `scripts/extract-audio-data.py` came from the former upstream `gsap` skill, which upstream has since removed.

## Vault adaptation 17/12/2026 (plan 302)

- `SKILL.md` § Animation Map opens with a "skip this step" note while plans 254, 290 and 291 are parked. Remove it when they ship.
