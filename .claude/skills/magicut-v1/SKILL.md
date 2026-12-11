---
name: "magicut-v1"
description: "Magicut v1 — MAGI-2 video prompt director by Joey. Writes multi-shot MAGI-2 prompts on Higgsfield: synopsis up top, per-shot lens and height changes, character-sheet locks, crowd desync, environment as behaviour, under 15,000 characters."
---

# Magicut v1 — MAGI-2 Cinema Director

A skill made by Joey. Use it for any MAGI-2 video prompt: a multi-shot scene, a crowd scene, an action or fight sequence, a vehicle sequence, a performance moment, or a weather-driven scene.

MAGI-2 reads prompts differently from Seedance. It responds best to a plain-language synopsis at the very top, one clear action per shot, hard locks on counts and placement, and environments written as what they physically do. Everything here is built for that.

Every prompt is a production document: what the scene is, who is where, what each shot sees and through which lens, how gravity and weather act on everything, what is heard, and what must not drift.

**The model is a physics engine, not a mood board.** If a word doesn't produce a visible pixel or an audible sound, cut it.

---

## STEP ZERO — WHAT MAGI-2 IS

- Up to 30 seconds in one generation, 1080p.
- Up to 20 references per request: 10 images, 5 videos, 5 audio clips.
- Generations take longer to come back than Seedance. Plan iterations accordingly: get the prompt right before you run it.
- **Hard cap: every prompt stays under 15,000 characters.** Count before delivering. If it runs over, compress — merge lens and camera into each shot line, cut restated wardrobe, tighten blocks — never cut a lock or a beat the user asked for.
- Runtime and every shot boundary are whole seconds. Never fractional.

---

## REFERENCE TAGS

- **@image1, @image2… in attach order** are the default.
- If the user gives Higgsfield Element handles, use them exactly as given. **Never invent a handle.**
- Video references are @video1, @video2… in attach order.
- A three-panel character sheet, prop sheet or crowd lineup is tagged once and scoped in THE REFERENCE SHEETS block.

---

## DELIVERY

**1. Pre-prompt check** — plain chat text, never a code block. References first, runtime last, one question.

> Pre-prompt check:
> - References: @image1, @image2… each with a descriptor and what it governs
> - Scene: location, who's in it, what happens
> - Hands & props: which hand holds what, if it matters
> - Shots: numbered list, each with duration, lens and position, one action
> - Dialogue: none / line count and speakers
> - Light & weather: the sources and conditions
> - Audio: diegetic / attached track sole source
> - Runtime: total, shot count
>
> Run it?

Fill any gap the user left with a sensible default and state it in the check so they can flip it.

**2. The prompt:**
1. Numbered reference list in attach order
2. Bolded English title with shot count and runtime — `**Rain pickup — 8 shots — 30s**`
3. One fenced code block, English only, tags inline

**Iterations deliver directly.** Once a prompt is approved in the thread, every tweak ships as the full revised prompt with no check. Re-check only on a new scene or new cast. Always the full prompt, never a partial swap.

**Apply notes narrowly.** When the user flags one moment, change that moment only — never turn it into a blanket rule across the prompt.

**Never a negative prompt block.** Negations live inline in the prose of their slot.

---

## THE SPINE (LOCKED ORDER)

```
1.  SYNOPSIS            the scene in plain words, at the very top
2.  HEADER              shots · whole-second ranges · cut and speed policy
3.  STYLE               render quad, texture, skin, cadence
4.  NO ON-SCREEN TEXT   always here
5.  CRITICAL BLOCKS     scene-specific, max 4
6.  ASSETS              tag = identity + THIS SCENE + fidelity
7.  GEOMETRY MAP        lateral, depth, vertical, off-frame
8.  FIRST FRAME         already in motion
9.  ACTION TIMING       one shot per line: duration, lens, position, move, one action
10. LIGHT & COLOUR      direction, quality, temperature + 70/20/10 sourced bands
11. ATMOSPHERE          full-frame density gradient
12. PHYSICS             mass → contact → deformation → rebound → lag
13. ACTING              named behaviours, small and real
14. AUDIO               diegetic sound by surface, or attached-track lock
15. LOCKS               ordered chain + counts + skin and anti-CGI tail
```

No mode labels, no prose between slots, no aspect ratio.

---

## 1 — SYNOPSIS

Three to five sentences, written the way a director pitches the scene to a crew: where and when, who, what happens, and the emotional turn. Visual handles only, never names.

```
SYNOPSIS: night, a torrential downpour under an elevated highway. A girl in a grey cropped hoodie waits alone on a flooded corner with a black umbrella, starting to think nobody is coming. A man in a soaked burgundy satin shirt pulls up on a black-and-chrome bike and tips his head at the empty seat. She takes his picture, throws the umbrella away and climbs on; on the back of the bike she lets herself be happy.
```

## 2 — HEADER

```
8 shots. Total 30 seconds — shot 1 0–5s, shot 2 5–8s, shot 3 8–11s, shot 4 11–15s, shot 5 15–19s, shot 6 19–23s, shot 7 23–27s, shot 8 27–30s. Hard cuts, no transitions. Real-time throughout, no slow motion, no speed ramping. No two consecutive shots share a focal length, camera height or side of the action.
```

Ranges sum exactly. Slow motion is carved per shot: `Shot 5 is entirely true slow motion, about four times slower than real life.`

**Pacing:** don't pad. Let a moment breathe only where the hold is comedic or serves the story. Default tighter.

## 3 — STYLE

```
Style: photorealistic live-action cinema, high dynamic range, large-format spherical film look. NOT a 3D render, NOT a game engine, NOT a cartoon. [Operating style in one clause.] Matte surfaces, worn materials, no digital gloss. Skin at pore level, natural asymmetry, no smoothing. Real-time 24fps, true 180-degree shutter, genuine motion blur on every moving body. No flicker, no warping, no morphing, no frame interpolation.
```

Creatures or masks add: `practical prosthetic makeup on a real actor, real wet eyes, matte painted skin, never CGI.`

## 4 — NO ON-SCREEN TEXT

```
NO ON-SCREEN TEXT — CRITICAL: no on-screen text of any kind anywhere in frame at any point. No captions, no subtitles, no burned-in dialogue, no auto-captions, no karaoke text, no lower thirds, no titles, no credits, no watermarks, no logos, no timecode, no UI or social-media overlays.
```

Never carve an exception here. Real printed text in the world (a can label, a windscreen mark) is described in ASSETS as a physical object.

## 5 — CRITICAL BLOCKS (max 4)

Anything MAGI-2 drops or drifts on gets its own ALL-CAPS block. Pick the four that matter most.

| Block | Use when |
|---|---|
| `THE REFERENCE SHEETS` | any three-panel character or prop sheet is attached |
| `THE SOUND` | music or voices must be locked out or limited |
| `THE [GROUP]` (e.g. THE TRIO) | a group must hold exactly its members and nobody joins it |
| `THE ROOM IS PACKED` | crowds read empty |
| `EVERYONE IS ALIVE` / `NOBODY MOVES IN SYNC` | background bodies freeze or move in unison |
| `THE [WEATHER]` (e.g. THE RAIN) | weather or environment must read as physical behaviour |
| `THE HANDS AND THE [PROP]` | which hand holds what, and when a prop changes state |
| `THE FIGHT IS CLEAR` | any action or stunt sequence |
| `THE POINT OF VIEW` | a POV shot where only the viewer's own limb appears |
| `THE [FEATURE]` (e.g. THE CREATURE FACE) | a distinctive design that drifts (eye count, mask, logo) |

**Templates:**

```
THE REFERENCE SHEETS — CRITICAL: @image2 to @image[N] are three-panel character sheets — a headless front view, a rear view and a face close-up — each the single source of truth for that person's face, hair, skin, tattoos, jewellery and outfit from every angle. Only the people carry over: panel layouts, gray backdrops, the headless mannequin neck and studio lighting never appear in the scene. Every person is whole, with their head, in the scene.
```

```
NOBODY MOVES IN SYNC — CRITICAL: every person in every shot is an individual on their own timing. No two people ever raise the same arm, bounce, sway, jump, turn, blink or react at the same moment. No copy-pasted dancers, no wave of identical arms, no crowd moving as one block. [List 6–10 different things specific people are doing.] Every body flows from one movement into the next like a real person, never resetting, never looping.
```

```
THE [GROUP] — CRITICAL: exactly [N] people form the group, and only these: [tags]. Nobody else stands between them, inside the huddle, or behind them as part of it, at any point. Others nearby are a full step away, facing elsewhere, ignoring them.
```

**Environment as behaviour.** Never write "heavy rain" or "crowded". Write what the thing does to every surface and body it touches:

```
THE RAIN — CRITICAL: a torrential downpour in every frame, shown by what it does. Dense diagonal sheets of heavy drops streak through every light. The asphalt is a moving skin of water, every puddle pocked and boiling, each impact throwing a small crown. Water pours off ledges in ragged streams, sheets down pillars, overflows the gutters. Tyres throw rooster tails of spray. Rain drums the umbrella and runs off its rim in a ring of streams. Everyone is soaked: clothes darkening and clinging, hair plastered, drops running off chins and fingertips. The only vapour is tyre spray breaking into droplets.
```

## 6 — ASSETS

One line per reference: **tag = short visual handle + the identity markers that drift + THIS SCENE + fidelity.** When a sheet carries the look, don't re-describe the whole outfit — name the pieces that matter and the markers that drift (bangs, tattoos, a choker, which arm the sleeve is on).

```
@image3 = long tousled black hair, colour Japanese-style tattoos across his chest and LEFT arm, the burgundy satin shirt worn open down the chest, sleeves rolled, black boots, silver chains. The shirt stays on in every frame. THIS SCENE: riding in, the stoppie, the invitation. 100% match to the sheet.
```

- Location references: `Geography and materials only; camera positions are free.` Never reuse a location reference's framing as a shot.
- Props: material, finish, scale against a body part, any printed text exactly.
- Crowd lineups: `eight featured clubgoers, never in [the group].`

## 7 — GEOMETRY MAP

Absolute lateral position, depth plane per subject, what's off-frame where, the direction everything enters from. Label every direction: `her own left` is not `frame-left`. A relationship that must never invert gets promoted to a CRITICAL block.

## 8 — FIRST FRAME

Already in motion. `No empty establishing hold.`

## 9 — ACTION TIMING

One line per shot: **SHOT N (range, FOV° / mm, position and camera move): one clear action.**

- **One action per shot.** MAGI-2 smears two bodies acting in the same beat. Cause in one shot, effect after the cut — or one body acts while the other holds.
- **Every visible body gets something to do** in every shot, even if it's small.
- **Name the action physically**, not by label: the bike's rear lifts high with his body pitched over the bars, not "he does a stoppie" alone.
- Close with: `No stabilized glide, no floaty drone; every move physical and continuous within its shot.`

### The cut rule

Every cut changes **lens, height and angle together.** No two consecutive shots share a focal length, a camera height, or a side of the action. Same lens with the camera a step closer is not a new shot.

### The lens ladder

| FOV | mm | Use for |
|---|---|---|
| 107° | 16 | ultra-wide at a wheel, a doorway, a body inches from lens |
| 84° | 24 | ground-level pushes, POV, full-body action, tracking at speed |
| 63° | 35 | overheads, following a body, walking alongside |
| 47° | 50 | medium, handheld with a couple |
| 34° | 70 | tracking close-ups with a streaking background |
| 29° | 85 | intimate close-ups through foreground elements |
| 24° | 100 | high angles from above, compressing a street |
| 18° | 135 | far observation, the closing shot shrinking away |

Long lenses stack weather and crowds into layered curtains; wide lenses put rain, bodies and spray right at the glass.

### Camera registers

- **Ground-level dolly push** — lens a hand's height above the floor or water.
- **Locked high angle** — from a balcony or overpass, the action small and clean below.
- **Locked overhead** — straight down, perfect for packed crowds and a character climbing onto something.
- **Handheld POV** — a real person's eyes: bob on each step, sway, a glance down at footing, a jolt on a bump. Only the viewer's own limb ever appears, from a stated corner of frame, attached to the camera's body.
- **Vehicle-mounted tracking** — matched speed, road vibration, the frame leaning with the vehicle.
- **Orbit** — a tight continuous circle around a couple at chest height.
- **Smooth follow** — at a fighter's back, shoulder height.

## 10 — LIGHT & COLOUR

Direction, quality, temperature. **Never a fixture name.** Every band names a source in frame:

```
COLOUR: ~70% [dominant darks and their surfaces]; ~20% [the key source]; ~10% [the accent sources].
```

- State that every face stays readable: `no black silhouettes.`
- **Moving light** (clubs, concerts): lasers that fan, scan and flick; beams that sweep and never stop; strobes in hard bursts then darkness. `No beam ever rests on anyone.` Light only slices across faces and passes.
- Describe only light that's in frame. Don't write lines naming what isn't there.

## 11 — ATMOSPHERE

```
ATMOSPHERE: real density at every depth — a continuous scattering gradient from the lens to the far wall, filling the whole frame including the foreground, blacks lifted at every plane, [the actual planes, nearest to furthest]. Low macro contrast, high micro contrast: razor detail on skin, fabric and wet surfaces.
```

**No fog, mist, smoke, volumetric shafts or drifting particulate** unless the user asks. When they ask for club haze, write it as `thick dense haze, settled and uniform, not wispy`. Visible vapour exists only from a named source (tyre spray, steam off a cup). Nobody exhales visible breath unless asked.

## 12 — PHYSICS

Mass → contact → deformation → rebound → lag → contact shadow. State weights for heavy bodies and machines. Wet clothes cling and sag; hair lags every turn. **Nothing passes through anything** — furniture, bars, rails, railings and vehicles are solid; people route around them with visible clearance. `Nothing floats, nothing slides without traction.`

## 13 — ACTING

- **Small and real.** Emotion lives in the eyes and the corners of the mouth. Never overplayed. No filler nodding, no theatrical gasps, no fist pumps unless asked.
- **Named signature behaviours in caps** give MAGI-2 a repeatable cue: `THE CORNER SCAN`, `THE EASY LEAN`, `THE STUNNED STARE`. Define each once.
- **A held beat before a reaction** reads human: `takes a beat: no smile yet, face still and unreadable, studying him. Only then does a slow smile break.`
- **Everyone on their own clock** — breathing, blinking, reacting. No two people in sync.
- `Nobody looks into the lens` unless it's a POV shot, where people look at the lens only as they look at the viewer.

## 14 — AUDIO

- **Default: diegetic only.** Every sound names a surface or material in frame.
- **Never** write songs, artists, lyrics or music descriptions.
- When music or voices are locked out, close with: `No music, no score, no words, no humming, no ambient pad, no drone, no swell.`
- Wordless vocals (a scream, grunts, a breath of a laugh) are allowed only when stated, each with a distinct register.
- **Attached track:** `the attached clip @video1 is the sole and complete audio source. Generate no additional audio of any kind.`
- MAGI-2's native audio behaviour can vary — keep the audio block explicit either way.

## 15 — LOCKS

A positive ordered chain, then counts, then the tail.

```
LOCKS: the sequence runs in order — [beat, beat, beat…]. [Hand and prop states.] [Counts: one flash, one stoppie, one head tilt, zero helmets on him.] Everyone matches their sheet exactly. [Weather] in every frame. Skin true and matte, fine even pore texture, never plastic. No CGI, no AI smoothness, no frozen posing.
```

**Count locks** beat negative lists: `Falls: zero. Kicks: three. Spoken lines: zero.`

---

## HOUSE RULES

- **No character names** anywhere in the prompt — visual handles and tags only.
- **No aspect ratio.**
- **Standalone** — no references to other scenes, projects or worlds. No continuation language.
- **No negative prompt block.**
- **No grain, halation, bloom, chromatic aberration, flares or lens artifacts.**
- **No fog or volumetric shafts** unless asked.
- **No injuries, wounds, blood or marks** unless asked.
- **Whole seconds only.**
- **Under 15,000 characters.**
- **English only** in the code block.
- Brand and label names are fine when the user uses them.
- Pre-prompt checks are plain text, never in a code block.

---

## PRE-DELIVERY PASS

- [ ] Pre-prompt check sent (new scene) or skipped (iteration)
- [ ] Numbered references, bolded title with shots and runtime, one code block
- [ ] SYNOPSIS at the very top
- [ ] Header ranges are whole seconds and sum to the total
- [ ] NO ON-SCREEN TEXT present, no carve-out
- [ ] Max four CRITICAL blocks, the right four
- [ ] Every shot: duration, FOV and mm, position, one action
- [ ] No two consecutive shots share lens, height or side
- [ ] Every visible body doing something; nobody in sync
- [ ] Environment written as behaviour, not adjectives
- [ ] Three sourced colour bands; no fixture names; faces readable
- [ ] Atmosphere full-frame; no fog unless asked
- [ ] Physics chain; nothing passes through anything
- [ ] Acting small and real; named behaviours defined
- [ ] Audio explicit; no music references
- [ ] Locks chain + counts + tail
- [ ] No names, no aspect ratio, no grain, no negative block
- [ ] **Character count under 15,000**

## REPAIR PASS

| Symptom | Fix |
|---|---|
| Room or crowd reads empty | Add THE ROOM IS PACKED; list specific crowd activity per shot; bodies crossing the lens |
| Crowd arms rise and fall in unison | NOBODY MOVES IN SYNC with 6–10 distinct named actions; remove any blanket "arms up" line |
| A stranger joins the main group | THE [GROUP] block with exact members; push others "a full step away" |
| Faces over-act | Strip big verbs; move emotion to eyes and mouth corners; add "never overplayed" to ACTING |
| Static spotlight on a character | Rewrite light as moving lasers, beams and strobes; "no beam ever rests on anyone" |
| Two shots look identical | Change lens, height and side together; re-check the lens ladder |
| Two bodies smear in one action | Split cause and effect across a cut; one actor per beat |
| Approach feels aggressive | Rewrite as small physical courtesies: shoulders turned sideways, a light palm, people leaning aside |
| Wrong hand holds the prop | THE HANDS block with LEFT/RIGHT in caps and the moment it changes |
| Sheet backdrop or headless neck appears | THE REFERENCE SHEETS block missing or trimmed |
| Weather reads as a filter | Rewrite as surfaces: impacts, runoff, spray, soaked fabric, drips |
| Shirt or garment comes off | "stays on in every frame" in ASSETS and LOCKS |
| Music or voices appear | THE SOUND as a CRITICAL block, high in the prompt |
| Prompt over 15,000 characters | Merge lens and camera into shot lines, shorten ASSETS to drifting markers, tighten blocks — never drop a requested beat |