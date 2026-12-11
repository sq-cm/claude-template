# World bible

Builds the documents that keep a production consistent: the canon, the world bible, character and outfit bibles, the reference library index, shot specs and schematic maps. These are records and briefs, not prompts. The prompts come from the skills these documents feed.

## Before a production exists

`story-bible-builder` turns a story into one dense canon document by interviewing the user. Use it when there is a story but no shots or references yet. Save its output by the file rule in `SKILL.md`, not the path the skill names. Once shots start, the canon feeds workflow 1 (world bible) and workflow 2 (character bibles).

## Templates

All in `references/`: `WORLD-BIBLE-TEMPLATE.md`, `CHARACTER-BIBLE-TEMPLATE.md`, `OUTFIT-BIBLE-TEMPLATE.md`, `REFERENCE-LIBRARY-TEMPLATE.md`, `SHOT-SPEC-TEMPLATE.md`, `SCHEMATIC-MAP-TEMPLATE.md`. A template that opens with a contents comment: delete the comment when filling it.

## Workflow 1: world bible

Run this first on a new production. Character work can start before it is complete, but the register and the palette grade must be filled before any plate or video prompt is written.

1. Fill `WORLD-BIBLE-TEMPLATE.md` from the brief.
2. Pick the register from `scenecraft-v1` § REGISTERS. Every plate and video prompt uses it unless a shot notes a deliberate change.
3. Lock the palette grade: dominant tones, colour temperature, grade style.
4. List the recurring locations and flag each one that needs a plate (`playbooks/locations.md`).
5. List the characters who need a character bible.

## Workflow 2: character bible

Run this for every named character before any outfit, plate or video prompt is written for them.

1. Collect the character brief and any reference images.
2. Fill `CHARACTER-BIBLE-TEMPLATE.md`: identity, voice register, wardrobe states, identity markers, locked references.
3. Mark each reference still to be built as PENDING: face lock (`castkit-v1` station 0), outfit images (station 2), character sheet (station 4), and a `voicesheet-v1` reference if the character speaks.
4. Show the spec back to the user. Mark nothing LOCKED until they confirm it.
5. Add the character's entries to the reference library index (workflow 3).
6. Once the wardrobe states are confirmed, fill `OUTFIT-BIBLE-TEMPLATE.md` for any character whose palette, silhouette or identity markers must hold across outfits. The character bible wins any conflict.

Rules for the bible:

- Describe identity by what is visible: build, bone structure, hair, skin, eye shape, and markers such as piercings, scars, beauty marks, tattoos and signature jewellery. No ages. Names and brand names follow the studio rules in `SKILL.md`.
- The voice register (timbre, cadence, phrasing) is not visual. It carries into `shotcaller-v2` § 15 — AUDIO and into `voicesheet-v1`.
- Each wardrobe state gets a slug (`ZARA-OUTFIT-A`, `ZARA-OUTFIT-A-RAINY`) so a shot spec can name it exactly.
- When a character or a wardrobe state counts as LOCKED: `playbooks/characters.md`, step 5.

## Workflow 3: reference library index

Every approved reference gets an entry in `REFERENCE-LIBRARY-TEMPLATE.md`: face locks, outfit images, character sheets, voice references, plates, vehicles and props.

Each entry records:

- the slug (rules in `playbooks/characters.md` and `playbooks/locations.md`);
- the type;
- the status: PENDING, BUILT or LOCKED;
- the file path or Higgsfield library name;
- the skill that built it, with its station or plate type;
- the Element handle, if the user saved one;
- notes: wardrobe state, conditions, which character it belongs to.

Record an Element handle only as the user gives it, character for character. Never make one up from a slug or a name (`shotcaller-v2` § REFERENCE TAGS — ELEMENTS FIRST). A reference with no handle is attached as a plain image.

## Workflow 4: shot spec

A shot spec is the brief a prompt skill writes from. It is not a prompt. Fill `SHOT-SPEC-TEMPLATE.md` with:

- the shot ID and its place in the sequence;
- the destination skill: `scenecraft-v1` for a still, or for video the skill `playbooks/video-prompt.md` picks;
- the dramatic moment, in one or two sentences, with no camera grammar;
- the characters in frame, each with their bible slug and wardrobe slug;
- the references to attach, from the index: characters first, then plates, then vehicles and props. On Seedance the cap is 9 image references on 2.0 and 50 on 2.5, so ask the target version first;
- the register;
- framing notes: wide, medium or close, and the depth layers;
- the runtime, for video only. It is never a default: it comes from the user;
- what the shot must match from the shots next to it;
- wardrobe changes the reference image can't show (damp, dirty, torn).

The spec leaves out prompt grammar, slot structure and handles written into prose. The destination skill places those (for `shotcaller-v2`, § 5 — ASSETS).

Before a video shot spec goes to its skill, run `playbooks/continuity-check.md`.

## Workflow 5: schematic map

Build one for any location where a prop's or a person's position must repeat across shots.

1. List every prop or landmark that must stay in place.
2. Write the diagram prompt for GPT Image 2: top-down view, labelled, clean linework, no shading, no perspective. This is the only prompt this playbook writes, because it is a utility diagram, not a photographic still.
3. Give the prompt to the user to run, and record the saved diagram's path.
4. Take the locked facts from the diagram into `SCHEMATIC-MAP-TEMPLATE.md`: where each prop sits, its size against a human figure, and the clearances.
5. Link the map from the world bible's entry for the location and from every shot spec set there.

The map records where things sit in the place. `shotcaller-v2` § 6 — GEOMETRY MAP records where they sit in one frame: left, middle or right, and the depth plane. Use the map to decide each subject's position in frame, and write only those frame positions into the Geometry Map, not the map's measurements. `shotcaller-v2` § 16 — LOCKS then holds the staging across cuts.

## Batches

Once the world bible's register and grade are filled, character bibles can be written in parallel, one helper each. Shot specs for a sequence can be split one helper per shot once the index is up to date.
