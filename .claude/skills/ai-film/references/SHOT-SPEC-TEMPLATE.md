<!-- Template contents: Dramatic moment · Characters in frame · Reference-image assignments · Register · Framing notes · Runtime (video shots only) · Audio notes (video shots only) · Continuity with adjacent shots · Pre-handoff continuity checklist · Destination handoff. Delete on fill. -->
# Shot Spec — [SHOT-ID]

> This is a spec, not a prompt. It tells the destination skill what the shot needs. That skill writes the prompt from it. Do not include image-prompt grammar or video-prompt slot structure here.

**Project:**
**Shot ID:** (e.g., S01-E02-003 or a simple slug like CLIFFSIDE-RAIN-01)
**Sequence position:** (e.g., Scene 2, Shot 3 of 5)
**Destination skill:** [ ] scenecraft (still) / [ ] shotcaller (Seedance video, narrative or commercial) / [ ] other video skill, named: ______ (see `playbooks/video-prompt.md`)
**Date:**

---

## Dramatic moment

What is happening in this shot? Describe the moment, not the camera — one or two sentences. The destination skill translates this into camera grammar.

(e.g., "The driver sits sideways in the open car door in the rain, watching the horizon, a moment of stillness before the next scene. The car's pop-up headlights cut twin cones forward through the falling rain.")

---

## Characters in frame

| Character slug | Wardrobe state slug | Condition delta | Character bible |
|---|---|---|---|
| `[CHAR-SLUG]` | `[OUTFIT-SLUG]` | (e.g., jacket removed / hair damp from rain) | `[CHAR-SLUG]-BIBLE.md` |

**State-change deltas** — wardrobe or condition details not visible in the locked reference images that must be written into the prompt:

- (e.g., "[CHAR-SLUG]: jacket removed in this scene — reference shows jacket on. Note for the character's Assets line.")
- (e.g., "[CHAR-SLUG]: oxblood corset is damp, fabric darker where rain has soaked in — the outfit reference is dry.")

---

## Reference-image assignments

Pull from the reference library index. Canonical character references first, then environment plates, then vehicles and props. Cap for Seedance: 9 image references on 2.0, 50 on 2.5. Confirm the target version first.

| Priority | Element tag | Library slug | Reference type | Notes |
|---|---|---|---|---|
| 1 | `@[semantic_tag]` | `[CHAR-SLUG]-FACE-LOCK` or `[CHAR-SLUG]-OUTFIT-[SLUG]` | Character canonical | |
| 2 | `@[semantic_tag]` | | | |
| 3 | `@[semantic_tag]` | | | |
| … | `@[semantic_tag]` | `ENV-[SLUG]` | Environment plate | Carries world geometry |

**Total reference count:** [N] of 9

**Canonical-over-plate check:** Every named character and vehicle in this shot has their canonical reference in a dedicated slot. (Confirm: yes / no — if no, flag as a library gap.)

---

## Register

**Register:** [ ] Narrative / [ ] Editorial / [ ] Action / [ ] Performance / [ ] Empty / [ ] Night exterior / [ ] Night lit interior or urban

**Deviation from world bible default?** [ ] No / [ ] Yes — reason:

---

## Framing notes

(High level only — the destination skill owns the exact camera grammar)

**Shot scale:** (wide / medium / close-up / extreme close-up)
**Depth layers:** (what is in foreground / midground / background)
**Camera movement:** (static / slow push / handheld / locked off / etc. — prompt suggestion only, final call is the destination skill's)
**Key compositional intent:** (e.g., character anchored left third, car in center midground / symmetrical two-shot with negative space at center / low-angle looking up at subject)

---

## Runtime (video shots only)

**Requested runtime:** [N] seconds

> Never assume a default. If the brief does not give it, ask before writing the spec.

**Shot count inside this Seedance prompt:** [ ] Single shot / [ ] Multi-shot sequence ([N] shots)

**Per-shot beats (if multi-shot):**
- Shot 1 (0–[N]s): [brief beat description]
- Shot 2 ([N]–[N]s): [brief beat description]

---

## Audio notes (video shots only)

Diegetic sounds to include in the audio block (shotcaller slot 15, Audio). No music, no lyrics.

- (e.g., continuous rain impact on car body and ground)
- (e.g., engine idle)
- (e.g., fabric movement on pose shift)
- (e.g., single mechanical wiper sweep at [timestamp])

---

## Continuity with adjacent shots

What does this shot need to match from the previous shot, or set up for the next?

**Must match from previous shot:**
- (e.g., "ZARA-OUTFIT-A-RAINY state — she has been in rain for the previous three shots, fabric should read damp throughout")
- (e.g., "Car headlights on and pop-up housings deployed — established in shot 01")

**Must set up for next shot:**
- (e.g., "Wipers are OFF throughout this shot — Shot 4 is the wiper-activation beat")

**Cross-shot locks (if multi-character)** — written as a positive ordered chain for shotcaller slot 16, Locks, never as a list of prohibitions:
- (e.g., "@zara_face holds the driver's seat and @owen_face holds the passenger seat continuously through the cut, same seating and same eyelines on both sides of it")

---

## Pre-handoff continuity checklist

Run before routing this spec to the destination skill. Check means confirmed, not assumed.

Character locks
- [ ] Face lock reference is LOCKED in the library index for every character in this shot
- [ ] Outfit reference is LOCKED for every wardrobe state in this shot (or PENDING build is flagged)
- [ ] All state-change deltas (damp, dirty, torn, jacket-off) are documented above under condition delta

Environment locks
- [ ] Environment plate is LOCKED (or PENDING and flagged as a library gap)
- [ ] Canonical-over-plate rule applied: canonical references in dedicated slots, plate does not substitute for any canonical reference

Register alignment
- [ ] Register matches the world bible (or the deviation is noted and approved)
- [ ] Register matches the scene plate's register if a scene plate is being used

Reference slots
- [ ] All element-tag assignments are pulled from the library index and recorded above
- [ ] Total reference count is within the target version's cap (9 on Seedance 2.0, 50 on 2.5)
- [ ] Priority order is documented

Image check (video shots only)
- [ ] Still checked: `[file path]` (N/A if the shot goes to video on references alone)
- [ ] Image check: PASS
- [ ] Whole-set check done for the scene

---

## Destination handoff

**Route to:** scenecraft / shotcaller / other video skill named above

**Handoff note to the destination skill:**
(Any additional context the skill needs that isn't captured above — unusual compositional requests, specific reference to a prior approved output the director should match, etc.)

---

*Shot spec complete. Route to destination skill.*
