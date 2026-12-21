# Locations

Builds the plates that hold a place: its geometry, light and set dressing.

## Skill

`scenecraft` writes every plate prompt. Its menu: A environment plate (nobody in it), B people-in-scene plate, C coverage set (several vantages of one place), D plate edit.

## Steps

1. **Read the world bible** if the production has one. The register and the palette grade must be filled in before any plate is written; if they are empty, fill them first (`playbooks/world-bible.md`, workflow 1).
2. **Only build what was asked for.** Don't propose a scene plate the user hasn't asked for.
3. **Load `scenecraft`** and follow it. Use the bible's register and grade. For a place where prop positions must repeat across shots, build a schematic map first (`playbooks/world-bible.md`, workflow 5) and give its locked facts to the plate.
4. **A plate with a character in it (Plate B)** needs that character's locked reference attached. No locked reference → go to `playbooks/characters.md` first.
5. **Give the prompt to the user to run.** When they report a render approved, record it in the reference library index with its slug, status, plate type and Element handle if saved. A scene plate or first frame headed for video also gets its file path recorded, because the image check opens it before the shot goes on (`playbooks/continuity-check.md`, "Image check").

## Slugs

`ENV-[LOCATION]-[CONDITION]` for a place (`ENV-GARAGE-NIGHT`), `VEH-[SLUG]-EXT` or `-INT` for a vehicle, `PROP-[SLUG]` for a prop.

## The canonical-over-plate rule

A plate carries the world's geometry. A character's own reference carries identity. A character who appears in a plate still gets their own reference in every later prompt; the plate never stands in for it.

## Batches

Several locations can be built in parallel, one helper each. A coverage set for one location is one item, because its plates must agree with each other.
