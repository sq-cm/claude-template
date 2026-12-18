# Make brand motion

Anything that moves for a marketing channel: social reels, ad cuts, animated logos, lower thirds, title cards, captions, looping web hero video, and the finishing of raw footage. AI video made on Higgsfield is not here; it goes to the `ai-film` skill.

## Intake

Confirm all six before any generation or build. Missing points are questions, asked together.

1. **Platform targets.** Instagram Reels, TikTok, YouTube Shorts, web hero, LinkedIn, presentation or other. This sets aspect ratio, duration and export specs.
2. **Duration.** Target runtime in seconds; list every cut (for example a 15 s cut and a 30 s cut).
3. **Visual style and brand constraints.** The brand system, source stills or style references, mood references, prior approved work. No visual reference → make the stills first with the images playbook, or ask.
4. **Content intent.** Awareness, product demo, campaign carrier, web section. It drives pacing and structure.
5. **Copy or script.** On-screen text, titles and voiceover come from the `copywriting` skill and are confirmed before production.
6. **Destination.** Who receives the final files and in what format: the `webflow` skill for a web embed, the project folder for client delivery, or a direct export for social upload.

## Pick the lane

| Lane | Who runs it | Output |
|---|---|---|
| **AI video** (Runway, Kling, Pika; Luma as a supplement) | a person, in their own account | generation prompts plus a run sheet |
| **Finishing** (After Effects, Premiere Pro or DaVinci Resolve) | a person, in their own app | a finishing spec |
| **Programmatic** (HyperFrames: HTML/CSS rendered to MP4) | the main session or a helper | the rendered file |

An agent can't drive the AI-video tools or the editing apps. For those lanes the output is text a person runs, and a clip is never reported as generated or graded. Many jobs use two lanes: AI-video prompts, then a finishing spec.

Where the brief names Checkpoint A, take the lane, the tool choice and the approach to it.

## AI-video prompts

- Pick the tool for the job: Runway for camera control and performance capture, Kling for longer clips and character consistency, Pika for quick social iterations.
- Translate the brief into concrete parameters. "Make it cinematic" becomes a shot: camera move (dolly in, rack focus, wide establishing), lens feel, light, grade.
- Keep seed and style consistent across a series of clips, and say which settings must stay fixed.
- One variable per iteration; the run sheet tells the person what to change next and what to log.
- Character consistency here means seed and style across a brand series only, never the narrative-film character pipeline.

## Finishing spec

For the person in After Effects, Premiere Pro or DaVinci Resolve: the edit (clip order, cut points, beat sync), the grade in specific terms ("grade warm, pull the highlights down, lift contrast in the mids"), titles and lower thirds with their timing, audio (music, voiceover sync, effects), and the export settings below. Optional helpers a person may use: ElevenLabs for voiceover, Descript for transcript-led edits, CapCut Pro for quick social edits.

## HyperFrames

For title cards, lower thirds, captions synced to audio, data in motion and audio-reactive pieces. Load the `hyperframes` skill to write the composition, `hyperframes-cli` to lint, preview and render, and `hyperframes-media` for text-to-speech, transcription or background removal. It needs Node.js 22+ and FFmpeg; `python3` only for audio-reactive data. Run each command as one line that starts in the destination folder, `cd "<destination>" && npx hyperframes …`.

## Export specs

- **Frame rate:** 24, 25, 30 or 60 fps, chosen for the destination and source footage.
- **Codec and container:** H.264 MP4 for most delivery; H.265 where supported; WebM for the web; ProRes for masters and hand-offs to an editor.
- **Social:** 9:16 for Reels, TikTok and Shorts (Shorts up to 3 minutes; Reels up to 20 minutes, though reels over 3 minutes are not recommended to new audiences, as of 12/11/2026); 16:9 or square for LinkedIn.
- **Web hero:** looping MP4 and WebM, a file-size target set for page performance, and a fallback still.
- **Presentation:** a high-resolution export for client decks.
- Export every cut the brief asks for, not one format.

## Quality check

Before anything moves on, check returned or rendered footage for temporal flicker, inconsistent motion, artefacts, watermarks and off-brand elements, and whether cuts land on the beat. Judge whether the motion looks intentional or artefactual.

## Deliver

Run the `verification-before-completion` skill on the package first.

- Platform-ready files, named to the project's convention, one per cut.
- The prompt log for every generation run, and a prompt library entry for a recurring brand look, saved in the project folder.
- **Web handoff package** when the destination is a site: compressed looping MP4 and WebM, the fallback still, naming and format notes. Name the handoff to the `webflow` skill in the reply without waiting to be asked; this skill never embeds.
- Compliance-sensitive pieces go through the QA Gate before client delivery.

## Done when

Every requested cut exists in the destination folder (or, for person-run lanes, the prompts and finishing spec do), with the prompt log, the export notes and the handoff named.
