# Continuity check

Three jobs: the paperwork check before stills go to video, the image check on each still, and sending a render that came back wrong to be repaired.

## Before stills go to video

Run this first, then the image check below, before any video shot spec goes to its skill (`playbooks/video-prompt.md`). Tick the boxes in the shot spec's "Pre-handoff continuity checklist" section.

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

**Stop.** Any character-lock box unticked, or any reference that is not LOCKED → don't send the shot on. Mark the shot spec DRAFT and list each PENDING build with where it gets built: `castkit` station 0, 2 or 4 (`playbooks/characters.md`), or a `scenecraft` plate (`playbooks/locations.md`).

## Image check

This check looks at the still itself. A video model carries whatever is in its start frame through the whole clip, and a still costs far less to put right than a render.

The still is the SCENE plate or the first frame the shot starts from. Run the check only on a still headed for video, once the paperwork boxes above are ticked; the still's own index row doesn't count against them. A shot that goes to video on references alone has no still: write N/A on both image-check lines in the shot spec.

1. **Get the images.** Open the still from the path in the shot spec or in its row in the reference library index. With neither, ask the user to share it. Then open the image file of every LOCKED reference in the shot spec's reference table, using the file path in the reference library index. A reference image you can't open is a gap: ask the user for the file, and until you have it leave its scores unjudged, because the bible's text can't stand in for the image.
2. **Compare side by side.** Set the still beside each locked reference in turn. Always compare with the locked reference, never with another shot's still or with what you remember of one. The whole-set check below is the one exception.
3. **Give six scores**, each `match`, `drift`, `fail` or `N/A`. Score Face, Hair and Outfit once for each character in the still. Score one difference once, under the first row that covers it:

   | Score | Judged against |
   |---|---|
   | Face | the face lock |
   | Hair and identity marks | the face lock, and the markers listed in the character bible |
   | Outfit | the outfit image for the shot's wardrobe state |
   | Props | the prop and vehicle references |
   | Plate | the environment plate: layout, set dressing, time of day |
   | Light and style | the world bible's register and grade |

   `match` means no difference the shot spec didn't ask for. `drift` is a small, local difference that one edit could put right, such as the right jacket in the wrong colour. `fail` is the wrong person, garment or place, or a difference too large for one edit. `N/A` means the shot has nothing for that score to judge, such as a shot with no props.
4. **List what differs** in a table with four columns: the element, what the reference shows, what the still shows, and a status. The statuses are `changed` (it differs and a state-change delta in the shot spec asks for that), `drifted` (it differs and nothing asks for that), `missing` (in the reference, absent from the still) and `added` (in the still, in no reference and not in the shot spec). A `changed` row doesn't lower a score. With nothing to list, say so in one line. When a detail is too small to judge, such as a hand, a marker or the text on a prop, ask for a crop or the full-size file and leave it unjudged until you have one.
5. **Give the verdict** the scores lead to, and show the user the scores and the table with it:
   - **PASS:** every score is `match` or `N/A`, and nothing is left unjudged. A still with a score left unjudged and no cause for a FIX or REDO has no verdict yet: it waits for the missing image or crop, and nothing changes in the shot spec or the index.
   - **FIX:** no Face score is `drift`, no score is `fail`, and one score is `drift`.
   - **REDO:** any score is `fail`, a Face score is `drift`, two or more scores are `drift`, or two repairs in a row have not brought a PASS.

   A PASS commits video credits, so don't give one to keep things moving. Don't list a difference you can't point to in the image either.

**Stop.** Only PASS goes on to video, and no shot in a scene goes until the scene's whole-set check below is done. On PASS, write the still's path in the shot spec and tick "Image check: PASS"; after a repair, also lift DRAFT and set the still's index row back to LOCKED. FIX holds the shot until the one repair is made and the new still has been through the whole check again, all six scores, because an edit can move something it wasn't aimed at. REDO stops the shot, and the still is built again (`playbooks/locations.md`). On FIX or REDO, mark the shot spec DRAFT and note the repair in it, so the next check can count them. In the reference library index, set each row at fault back from LOCKED to BUILT: the still's own row if it has one, and any reference the comparison showed to be wrong, once the user confirms that reference is the one at fault.

**Where a FIX goes.** A FIX is a repair note that says what is off, what the reference shows and that everything else must hold. This playbook writes no edit prompt; the skill that owns the image writes it from the note.

- The still drifted (plate, props, outfit, hair, a marker, light): the note goes to `scenecraft`, Plate D (plate edit). Its § REPAIR PASS may have wording for the symptom.
- A locked character reference is itself wrong, for example an outfit image that disagrees with the face lock: the note goes to `castkit` § REPAIR PASS, and the shot waits until that reference is rebuilt and locked again. Then check the still again.
- Face drift is a REDO, never a FIX.

**Whole-set check.** Once per scene, after every video shot in it that has a still has passed, put the passed stills side by side. Look for colour, light or style that shifts from shot to shot where no shot spec asks for it. A still that sits apart from the rest loses its PASS: its Light and style score becomes `drift` (FIX), or `fail` if one edit can't put it right (REDO), and the Stop rule applies. Run the whole-set check again once the repaired still passes. When the set holds, tick "Whole-set check done for the scene" in each of its shot specs.

Source: adapted, not copied, from Phase 4 "Image QA" of [dunkeyyfong/ai-film-director](https://github.com/dunkeyyfong/ai-film-director), MIT License, upstream commit `eeb6da7bf61efe0c12711f152ac74a068c1817f6`.

## A render that came back wrong

1. **Find out what is wrong.** Ask the user to describe it or share the render. Don't guess.
2. **If it's a continuity gap** (a missing reference, the wrong wardrobe state, drift from the bible), fix the bible or build the reference first.
3. **Send it back to the skill that wrote the prompt**, and use its repair section:
   - `shotcaller`, `magicut`, `motiondojo`, `scenecraft`, `castkit`: § REPAIR PASS.
   - `happydirector`: § Render review.
   - `voicesheet`: § TROUBLESHOOTING.
   - `seedance-bilingual-director` has no repair section: rewrite the prompt with that skill, naming what went wrong.
4. **A repair that changes a few lines** of an approved prompt skips the pre-prompt check. A rewrite does not.
