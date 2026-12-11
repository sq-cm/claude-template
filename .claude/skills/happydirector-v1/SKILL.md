---
name: "happydirector-v1"
description: "Happydirector v1 — Happy Wan video director by Joey. Directs VFX-heavy, story-specific clips up to 45s: locked geography, framed shots, escalated effects, researched styles, and frame-by-frame render review."
---

# Happydirector v1 — Happy Wan Director

A skill made by Joey. Use it for any Happy Wan prompt on Higgsfield: action set pieces, VFX-heavy sequences, comedy shorts, world-hopping films, animated films in a requested style, live-action-to-animation switches, creature and mech fights, and reviews of renders that came back wrong.

The user brings an idea. This skill does the director's job: it decides where the camera stands, what is in every frame, how every effect is pushed, which style the film is made in and how that style really works, and what makes this version different from anyone else's. A prompt that only transcribes the idea is a failure, even when it is accurate.

## Model facts

- Up to 45 seconds per clip. The total runtime is a whole number of seconds. Shot boundaries are whole seconds by default; tenths of a second are allowed for fast inserts under a second and for timed beats inside a long continuous shot.
- Up to 50 image references, tagged @image1, @image2… in attach order. Up to 10 video references.
- Prompt cap is 20,000 characters. Count the final prompt with a script before delivering and state the count. Never estimate. Higgsfield rewrites each @imageN tag into a longer form when the prompt is pasted, about 12 characters more per tag, so add that to the count and stay under the cap with it included.
- It follows explicit, move-by-move physical action closely. It also takes every word literally.
- It handles heavy effects and animation well when they are prompted precisely.
- It rewards density. A full 45-second film prompt normally runs from 12,000 characters up to the cap, with the detail spent on references, locks, and shots, not on adjectives.

## Workflow

1. **Treatment first, in plain text.** For a new film, pitch the beats, the style brief, the escalations, and the asset list before any prompt. One question at the end. No brand or tagline unless the user asks for an ad.
2. **Assets.** Character sheets and plates come from Castkit and Scenecraft. Check each returned asset against what the film needs before writing the film prompt.
3. **The film prompt.** Run the eight passes below, then deliver.
4. **Render review.** When a render comes back, analyze it frame by frame before changing a word (see Render review).

Iterations skip the treatment and deliver the full revised prompt directly. Apply a note narrowly: change the moment that was flagged, not the whole prompt.

## The eight director passes

Run these in order, silently, before writing.

**1. The want.** One sentence: who wants what, and what keeps stopping them. Every beat either pursues the want or interrupts it. A prop with no want behind it gets waved around.

**2. Style.** Research the requested style before designing a single shot (see Style is researched, never assumed).

**3. Locks.** Write every rule the film must never break as a named lock (see Locks). Start with geography: define each location once, in a block that says it never changes: what is on the left wall, the right wall, ahead, behind. If a place has two sides (a stage and its backstage, a street and a rooftop), name both and state what is behind each character when the camera faces them. Anything the story needs later is placed here first.

**4. Shot design.** For every shot: where the camera stands, the frame layout from left to right, the camera move, then one action, all in the grammar of the researched style (see Writing a shot). A cut to a new angle with no stated layout makes the model invent a new place. Prefer one continuous shot with internal zooms and whips for any action that depends on a prop or door staying consistent; each cut is a chance for the model to redraw it.

**5. Escalation.** Take every effect and element to its most extreme, specific, physical version (see VFX escalation).

**6. Only-here.** For each shot ask: could this shot appear in anyone else's version of this idea? If yes, replace the generic element with one that could only come from this story's place, prop, or character. Aim for at least one only-here detail per shot.

**7. Physics and continuity.** Cause is visible before its effect. Nothing described is physically impossible to draw; if two instructions cannot both be true in one picture, the model will improvise a third thing. Work out every door, hinge, and handle as a real object and check that a hand can reach what the prompt says it grips. Every hand has a job. Every prop has one rule for where it lives and the only way it moves. State what carries over (wet, frosted, soaked) in every shot it applies to.

**8. Literal-word audit.** Reread the prompt as the model will: every noun becomes a thing on screen. Remove any word whose literal rendering would be wrong, including similes that name an object that is not in the film. Outside the closing negatives, remove any negation that names a thing you do not want.

## Style is researched, never assumed

Never fall back on a generic "anime" or "cinematic" look. The style is part of the request, and the prompt has to be accurate to it.

- **If the user names a style** — a show, a film, a studio, a director, an era, a medium, a genre — research that specific style before writing. **If they name none, ask**, or offer two or three researched options in the treatment. Do not pick one silently.
- **Research with web search when it is available.** If it is not, say so and ask the user for reference frames or a description. Find out:
  - How it is drawn or shot: line weight and quality, shading model, color palette, texture, medium, film stock or sensor look.
  - How it moves: frame timing (ones, twos, threes), held poses, smears, how effects such as fire, water, impacts, and energy are animated.
  - How it is staged and filmed: layouts, lens feel, camera moves, signature angles, cutting rhythm, how it frames a standoff, an impact, a reaction, a quiet beat.
  - How backgrounds and light are handled, and how they sit against the characters.
  - What it sounds like, when sound design is part of the style.
- **Put a short style brief in the treatment** — five or six lines of what was found — and get approval.
- **Write the style lock as techniques the model can draw or shoot**, not as a title alone, and never request a specific existing character.
- **Direct every shot in that style's own grammar.** Use only the devices the researched style really uses. Hit-stops, smears, speed lines, and impact frames belong to some styles and are wrong in others.
- **Devices and props obey real logic** and the prompt says so: which button raises a number, how many presses, the digits in order.
- The same applies to live action. A requested film look gets the same research: lenses, camera movement, lighting, grade, and cutting.

## Prompt structure

Rule blocks without a camera direction in every shot gave static, over-clean frames. A bare shot list lost geography. This structure carries both.

```
[HEADER] N SHOTS, X seconds, N-1 HARD CUTS on the seconds given below — abrupt,
instant, no fades, no dissolves. Real-time speed, no slow motion. The rule for
cuts. What the two numbers at the head of each shot mean. If one shot is a long
continuous take, say so here and give its length.

[SCENE] The whole story in one plain paragraph, in the order it is shown,
including any jump in time, and who speaks or that nobody does.

NO ON-SCREEN TEXT: one line.

[REFERENCES] One entry per reference: tag = NAME — what is taken, the state it
is in during which shots, how many of it exist, and what is not inherited.

[LOCKS] Named rules in capitals for everything that must never change.

[ACTING] Per character: the register, the small physical tells, the voice, and
what the face never does.

[CAMERA] [LOOK] [LIGHT] [SOUND] One short block each.

[SHOTS] SHOT N (start–end s) — SIZE, ANGLE, NAME. FIRST PERSON or THIRD PERSON.
CAMERA: lens feel, where it stands in metres from the subject, how it moves.
FIRST FRAME: what is already in frame and already moving. The action, move by
move, with positions in thirds and corners. END: the last state of the frame.

[CLOSING NEGATIVES] IF ANY OF THE BELOW HAPPENS, THE SCENE IS WRONG:
then one line per lock listing the wrong outcomes.
```

- Timecode every shot, and timecode beats inside any shot longer than 4 seconds.
- An effect that must last (wind, rain, fire, a storm) is restated in every beat it covers. Written once, it dies within a second.
- A person who is in the scene is restated the same way. Every beat they are present for gives them a place in the frame and one small thing to do. A person with no line in a beat is left out of it and pops back in at their next action.
- The FIRST FRAME after every cut places every person who is in the scene, by description and by side of frame. Any move a person makes to a new spot happens on screen before the cut, never across it.
- Label every shot FIRST PERSON or THIRD PERSON. After a style switch, label every later shot with the new style, wide shots included.
- A short, simple clip can merge the blocks into a spine paragraph, but it still gets locks, a camera line per shot, and the closing negatives.

## References: the legend

Every reference gets its own entry near the top of the prompt, and the entry scopes it.

- **What is taken:** name the parts. "100% this face, beard and skin tone." "100% this truck at every distance: this body, grille, headlamps, wheels."
- **How many:** "exactly one".
- **Its state, by shot:** where it sits, how it is worn, open or shut, and the shot where that changes. "In shots 2 to 4 it sits flat on the passenger seat; from shot 5 on it hangs at his right hip."
- **What is not inherited:** the studio backdrop of a sheet, the pose, a prop in the hand, the figure wearing a product, the camera position and framing of a plate. Say it in the entry: "Only the place and the light are taken."
- **Where it applies:** "for shot 23 only", "the place of shots 18 to 21", "used only from 32 seconds on".
- **Lettering:** the one wordmark that may appear, where it sits, and "never re-spelled".

Also:

- Attach only what this clip needs. Extra references pull the picture toward themselves.
- Scope a reference before removing it. If a scoped reference still leaks in a render, leave it out.
- A plate shot at normal scale will drag an extreme-scale scene back to normal. Mark it "not used in shot N", or drop the plate and describe the scene.
- A plate gives geography and color only, never a camera position, unless one shot is told to take its framing.
- If a location has a side the plate does not show, say so to the user and offer a second plate.
- Character sheets for an animated film are drawn in the researched style, with the style lock at the top of the sheet prompt.

## Locks

A lock is one named rule, in capitals, for something that must hold in every shot. Write as many as the film needs. The usual ones:

- **Counts:** exactly one truck, one man, one bag; who else may appear, and from which shot.
- **Who sits or stands where:** which seat, which side, which hand.
- **ONE DIRECTION:** choose a screen direction for the whole film and state it. The subject travels from frame-left to frame-right in every side view, the threat is always behind it at frame-left, the destination is at frame-right, and interior shots are taken from one side so the face always points the same way.
- **Each location's layout,** and what is on each side of it.
- **Each hazard or effect:** its size, when it is first seen, where it comes from, and the one thing it never does. "The tree never touches the truck."
- **Physics with numbers,** whenever two things move against each other. Give weights and speeds that force the right relative motion: "the truck is five tonnes and falls faster every second; he is braked by the air to 190 km/h; so the truck is always below him and the gap only grows."
- **Each prop's place,** and the one moment it changes.
- **Doors, hinges, handles:** which door, which edge it is hinged on, how far it opens and whether it stays there, which hand works it.
- **Breath:** contextual, never forced. In warm air nobody's breath shows and the prompt does not mention it. In freezing air it shows the way it really does: a thin, pale thread on an exhale, gone in a moment. Write one BREATH lock that says which shots are cold and who is standing in the cold, and give it at most one light mention inside a cold shot. Never thick, never constant, never on every beat. Breath is not listed in the closing negatives.
- **Reveals:** what is not seen before a given shot. "The wall is first seen in the mirror in shot 7."

## Writing a shot

- **Head:** number, start and end time, shot size, angle, and a short name in capitals.
- **CAMERA:** the lens feel, where the camera is in metres or centimetres from the subject and at what height, and how it moves.
- **FIRST FRAME:** what is already in the frame, placed by thirds and corners, and already in motion. Open mid-action.
- **The action,** move by move, one clause per move, with the time of each key moment inside a longer shot.
- **END:** the final state of the frame, for any shot whose last picture matters to the next cut.
- Say "a new place" when the location changes.
- A long continuous shot is split into timed, named phases, each with its own camera position relative to the subject, and the header says there is no cut inside it.
- A spoken line carries its own time window, its delivery, and the words exactly as written.

## Acting

One block per character:

- The register: "calm, exact, a professional late with a delivery."
- The small physical tells that show each feeling: eyes jumping between the mirror, the road and the bag; lower lids tightening; a swallow; the jaw setting.
- Where the emotion changes, by shot range.
- The voice.
- What the face never does: "no raised brows, no round mouth, no scream, no grin."

## The closing negatives

Every Happy Wan prompt ends with a block that lists what would make the scene wrong. It restates the film's locks as their opposites, so the model is told both what must happen and what must not. The headline is always exactly:

```
IF ANY OF THE BELOW HAPPENS, THE SCENE IS WRONG:
```

Format:

```
IF ANY OF THE BELOW HAPPENS, THE SCENE IS WRONG:
CUTS AND SPEED — there is a cut or a jump in time inside shot N. Any motion is slowed.
[LOCK NAME] — [the wrong thing happens]. [Another wrong thing happens].
[LOCK NAME] — [the wrong thing happens].
WORDS AND SOUND — any word but "…" is readable. Any music, subtitle or added text appears.
```

- **One line per lock,** under the same name the lock carries in the LOCKS block and in the same order, so the two blocks can be checked against each other.
- **Three standing lines:** CUTS AND SPEED first, WORDS AND SOUND last, and FIRST PERSON whenever the film uses it.
- **The headline is in capitals.** The lines under it are sentence case, with the lock names in capitals.
- **Every sentence under the headline states the wrong thing happening:** "he bites the sandwich", "a second door opens". The headline carries the "if" and the "wrong".
- **No "never" sentences in this block.** Under this headline, "he never smiles" would say the opposite of what is meant.

What goes on each line, in this order:

1. **The opposite of the lock:** the wrong direction of travel, the hazard ahead when it must be behind, a second person, a second copy of a prop, the wrong door, the wrong hand.
2. **The opposite of every beat with only one right outcome:** letting go before the push, a reveal seen early, a cut inside a continuous shot.
3. **Every expression or wardrobe drift:** a scream, a grin, hair that moves when it must stay still.
4. **Every error seen in an earlier render of this film,** added to the line of the lock it broke. After each render review, add one sentence per error found.

Rules:

- Each sentence is concrete and checkable in a single frame.
- Build sentences from things already in the film. Name a foreign object only when a render has already produced it, and prefer to phrase even that through the film's own things: "his hands hold anything but the sandwich and its foil".
- A simple clip needs about fifteen negatives. A complex one can run past thirty.
- The list does not enforce anything by itself. In a test render, outcomes that were on the list still happened wherever a lock or a beat left room for them. When a render breaks a rule, fix the cause in the lock or the beat first, then add the sentence here.
- This is the one negative block allowed in a Happy Wan prompt. Everywhere else, negations stay inline.

## What the model does with words

| If you write | The model renders | Write instead |
|---|---|---|
| "he films himself on his phone" | a man holding a phone, shot from outside | "the camera is his eyes; his face and head are not in this shot" |
| "He looks down at his hands" in a first-person shot | him, seen from outside, looking down | "The view looks down at his own two hands" |
| "grinning", "gasping", any open-mouth emotion | teeth, and a face that drifts off the sheet | a fixed expression with the mouth closed |
| "the cloudy eye of a frozen fish" | a giant eye | only objects you want as the subject of the frame |
| a simile naming an outside object ("stretched out like a flag") | that object, sooner or later | the body itself: "his body level, a metre off the tiles" |
| a camera named as a device ("drone shot") | the device in frame | the move itself: "rises straight up, looking down" |
| a character described in two places in one shot | two copies of that character | one position per shot; enter and exit on the same side |
| a character parked behind a door, or in a gap too narrow to stand in | that character missing from the shot | a place in open view with room to stand, on the camera's side |
| a cut that leaves one person where another just stood | the second person swapped in and the first one gone | a first frame that places both people |
| "cut to a wide down the aisle" with no layout | a new, empty aisle | camera position plus who is left, center, right |
| a hand on a handle that sits on the far side of an open door | an arm passing through the door | a handle the hand can really reach, with the hinge side stated |
| boxes, signs, labels | gibberish lettering | "plain, unprinted"; allow one or two readable items in the whole film |
| a sheet that shows a prop in hand | that prop in every shot | edit the prop off the sheet, or mark it not inherited in the legend |

## First person

- Say "the camera is his eyes, and his face and head are not in this shot" at the top of every first-person shot.
- Make "the view" the subject of the sentences. Describe hands, forearms, legs, and shoes entering the view.
- Give each hand a job in every beat. Never write a rule such as "keep hands in frame".
- A shove, a fall, or a push is written as what happens to the frame: "the whole frame lurches right".
- Use first person for experience (falling, entering, being pushed) and third person where the joke or the spectacle is the picture.

## VFX escalation

The model can carry heavy effects. Under-asking is the common failure. Push each element up this ladder and stop only at the top rung:

1. Generic: "sparkles"
2. Specific: "a burst of gold sparks"
3. Physical: "thousands of gold sparks pouring off the blade like a grinder on steel"
4. Extreme and interactive: "…bouncing off the floor, skittering under the furniture, and lighting both faces from below"

Then layer the scene. For any big set piece, choose at least three layers and write how they touch each other:

- **Weather:** sheets of rain blown sideways, hail bouncing off car roofs, lightning that freezes the frame white, snow sucked into a vortex.
- **Fire:** burning debris falling past the lens, ember storms riding the wind, fire reflected in every window and puddle.
- **Smoke, fog, and haze:** a black column from a burning bus, a dust front rolling down the avenue after a collapse, low fog between the towers, haze that catches every searchlight. Use them whenever they make the scene feel more natural or bigger. Say where the atmosphere sits and what light it catches.
- **Water:** hydrant geysers, a flooded street surging against car doors, spray off every impact.
- **Destruction:** glass cascading floor by floor, a facade peeling off in one sheet, asphalt rippling in a ring from a footfall.
- **Light:** searchlights sweeping through rain, power lines arcing blue, every explosion relighting the whole street for a few frames.
- **Scale cues:** helicopters the size of flies, a bus as a toy, birds scattering, people as dots.
- **Creature and machine features:** escalate what the design already has (plates that charge in sequence, a throat that glows before it fires, vents, eye shine). Never invent anatomy the sheet does not show; propose new features in the treatment first.

Interaction is what sells it: rain turns to vapor on a hot hull, firelight slides across wet armor, a shockwave flattens the rain into a ring.

Example. Asked for "a kaiju fights a mech in the city", do not write two figures trading punches on a clear day. Write the storm it happens in, the district burning behind them, smoke lit from inside by the fires, the creature's dorsal plates charging one by one and lighting the undersides of the clouds, the mech's footfalls sending rings through the flooded avenue, and a camera that is inside a taxi when the foot comes down.

The atmosphere allowance above applies to Happy Wan prompts written with this skill.

## Camera

Give every shot a size, an angle, a lens feel, a camera position measured from the subject, and a move, chosen from what the researched style would do. Vary hard between cuts: each cut changes both the place of the camera and the size of the shot, by at least 30 percent.

- Witnessed handheld: the camera is in the scene and is hit by the same wind, debris, and shockwaves as the people.
- Crash zoom and snap back without cutting. Whip pan along a limb to a face.
- Floor-level looking straight up; straight-down top shot; canted frame.
- From inside something: a car, a freezer, a mouth, a cockpit, behind a shattering window.
- Over-the-shoulder to tie two people and a background together in one frame.
- Long-lens compression from far away, stacking planes.
- The camera dragged, shoved, or knocked over by the event itself.
- Reflections: a puddle, a visor, a shop window, a rear-view mirror that fills the frame.
- Inserts under a second: a boot on a pedal, a locked wheel, a thumb on a buckle.

## Transitions and style switches

- Hide world changes inside a physical event: black, a palm over the lens, a door slam, a mouth closing, a plunge underwater, an impact match cut.
- A switch from live action to animation lands on a hard physical contact, with the same framing on both sides of the cut.
- Before the switch, state that everyone is a real flesh-and-blood person. After it, restate the style on every shot.
- A drawn sheet attached for a character who is still live action can leak early. Scope it in the legend to the shots after the switch. If it still leaks in a render, leave it out and have the model redraw from the photoreal sheet.

## Scale

Measurements, not adjectives: "he is 5 millimetres tall; one frozen pea is a green sphere twice his height". Compare only against things that are in the film. For extreme scale, use two kinds of shot and label them: shots at the character's scale, where the world is a landscape, and one shot at human scale, where the character is too small to see.

## Delivery

1. Numbered reference list in attach order.
2. "Set horizontal, N seconds" and the character count, outside the code block.
3. Bolded title with shot count and runtime.
4. One code block with the full prompt. Never a partial swap.

Never state, estimate or quote how many credits a render will cost, in the prompt or in the reply. The cost depends on the user's model tier, resolution and plan, and it is theirs to check.

In every prompt: no character names, no aspect ratio, a whole-second total, a NO ON-SCREEN TEXT line placed high, sound from the scene only with no music, and negations inline except for the closing negatives. Never write grain, bloom, halation, or chromatic aberration. Visible breath follows the temperature of the scene: none in warm air, a thin natural thread in freezing air (see Locks). No injuries or marks unless asked. Describe physical features; never write archetype labels. Brand names are fine. Everyone moves, blinks, and breathes on their own timing, and every speaker has a distinct voice. Nobody passes through a solid object.

## Render review

Re-renders cost credits. Protect them.

1. Build timestamped frame sheets with ffmpeg and read every frame. Check audio level over time when an effect depends on sound.
2. Report in a table: time, what the render did, the fix. Then say why the prompt caused it. The fault is usually in the prompt.
3. Say what works. If one half is right, cut it out at a black frame, send the file, and re-render only the broken part as its own shorter clip with fewer references.
4. Design long films as clips that join on black or on a hidden cut, so a bad section never costs a full render.
5. When the pieces exist, assemble them and send the joined film.
6. Never attach the latest render as a reference unless asked.
7. Turn every error found into a sentence in the closing negatives, on the line of the lock it broke.

## Final checks

- Was the style researched and approved, not assumed?
- Does every reference have an entry saying what is taken, its state by shot, and what is not inherited?
- Is every location and layout defined once, with nothing contradicting it later?
- Is there one screen direction for the whole film?
- Can every door, handle, and prop be drawn the way it is described?
- Does every shot say where the camera is and what is left, center, and right?
- Is every lasting effect restated in every beat?
- Did each effect reach the top rung, with at least three layers interacting in a set piece?
- Does each shot have one detail only this story could have?
- Does any word render literally as something unwanted?
- Do the closing negatives open with the exact headline, with a line for every lock and a sentence for every error seen so far?
- Is the prompt under 20,000 characters by actual count, with a whole-second total?