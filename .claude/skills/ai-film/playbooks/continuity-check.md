# Continuity check

Two jobs: the check before stills go to video, and sending a render that came back wrong to be repaired.

## Before stills go to video

Run this before any video shot spec goes to its skill (`playbooks/video-prompt.md`). Tick the boxes in the shot spec's "Pre-handoff continuity checklist" section.

**Character locks**

- [ ] Every character in the shot has a LOCKED face lock in the reference library index.
- [ ] Every wardrobe state in the shot has a LOCKED outfit image.
- [ ] Every wardrobe condition that differs from the dry base (wet, torn, dirty) has its own slug, and its image is built or marked PENDING.
- [ ] Identity markers (piercings, scars, beauty marks, tattoos) are in the character bible and visible in the locked reference.

**Location locks**

- [ ] Every recurring location has a LOCKED plate, or is marked PENDING.
- [ ] Each character in a plate still has their own reference in the list to attach. The plate carries the place; it never carries identity (`playbooks/locations.md`).
- [ ] A location with a schematic map has the map linked in the shot spec.

**Register**

- [ ] The shot's register matches the world bible's, or the change is deliberate and noted.
- [ ] It matches the register of the plate the shot uses, if there is one.

**References**

- [ ] The references come from the index, characters before plates.
- [ ] The count fits the target's cap: 9 image references on Seedance 2.0, 50 on 2.5. Another model follows its own skill's limit.
- [ ] The order to attach them is written in the shot spec.
- [ ] Every Element handle is one the user gave. Any reference without one is attached as a plain image.

**Stop.** Any character-lock box unticked, or any reference that is not LOCKED → don't send the shot on. Mark the shot spec DRAFT and list each PENDING build with where it gets built: `castkit-v1` station 0, 2 or 4 (`playbooks/characters.md`), or a `scenecraft-v1` plate (`playbooks/locations.md`).

## A render that came back wrong

1. **Find out what is wrong.** Ask the user to describe it or share the render. Don't guess.
2. **If it's a continuity gap** (a missing reference, the wrong wardrobe state, drift from the bible), fix the bible or build the reference first.
3. **Send it back to the skill that wrote the prompt**, and use its repair section:
   - `shotcaller-v2`, `magicut-v1`, `motiondojo-v1`, `scenecraft-v1`, `castkit-v1`: § REPAIR PASS.
   - `happydirector-v1`: § Render review.
   - `voicesheet-v1`: § TROUBLESHOOTING.
   - `seedance-bilingual-director` has no repair section: rewrite the prompt with that skill, naming what went wrong.
4. **A repair that changes a few lines** of an approved prompt skips the pre-prompt check. A rewrite does not.
