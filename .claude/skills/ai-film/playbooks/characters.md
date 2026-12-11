# Characters

Builds the reference stills that hold a character's identity, and the voice reference for a character who speaks.

## Skills

- `castkit-v1` writes every character still prompt. It has five stations: 0 face lock, 1 additions, 2 outfit build, 3 outfit replacement, 4 character sheet.
- `voicesheet-v1` builds a speaking video character reference for Seedance. Use it only when the character has dialogue or sings.

## Steps

1. **Read the character bible** if the production has one (`[CHAR-SLUG]` file in the project's `02 Working/`). With no bible and more than one shot planned, fill one first: `playbooks/world-bible.md`, workflow 2.
2. **Load `castkit-v1`** and follow it. It asks once whether the character is photoreal or animated, and it never skips a station: no outfit before a face lock, no sheet before an approved outfit image.
3. **Give the prompt to the user to run.** When they report a render approved, record it in the reference library index (`references/REFERENCE-LIBRARY-TEMPLATE.md`) with its slug, status, the station that built it and its Element handle if the user saved one.
4. **For a speaking character,** once a character sheet is approved, load `voicesheet-v1` and follow its stages. Its last stage hands a reference prompt to `shotcaller-v2`.
5. **Mark the bible.** A character is LOCKED when the face lock is approved and indexed. A wardrobe state is LOCKED when its outfit image is approved and indexed.

## Slugs

`[CHARACTER-SLUG]-[TYPE]-[VARIANT]`, for example `ZARA-FACE-LOCK`, `ZARA-OUTFIT-A`, `ZARA-OUTFIT-A-RAINY`, `ZARA-SHEET-A`. A wardrobe condition that differs from the dry base (wet, torn, dirty) is its own slug and needs its own image.

## Batches

Several characters can be built in parallel, one helper each. Stations for one character run in order, because each needs the approved image from the one before.
