---
name: brand-visuals
description: Studio rules and job menu for commercial brand images and brand motion — AI images for thumbnails, blog and social posts, ads, icon sets and patterns through Gemini CLI and nanobanana; social reels, ad cuts, animated logos, lower thirds, title cards and looping web hero video as AI-video prompts, finishing specs or HyperFrames builds. Use for any request to make, edit or brief a marketing image or a piece of brand motion, "make a thumbnail", "icon set", "social images for the launch", "turn these stills into a Reel", "animated logo", "hero video for the homepage". Not for narrative-film stills or video made on Higgsfield (ai-film), copy or scripts, brand strategy, or embedding assets in a site.
---

# Brand visuals

This skill holds the studio's rules for commercial brand images and brand motion, and says which playbook does each job. Images are made with Gemini CLI and its nanobanana extension. Motion is either prompts and specs a person runs in their own tools, or a HyperFrames composition an agent builds and renders.

## Who runs the work

- **One image, one edit, one prompt set or one spec:** the main session does it itself. Load this skill, then open the playbook for the job.
- **A batch** (an image set, several platform cuts) **or a HyperFrames build:** the main session settles the approach first, with any Checkpoint A the job has (§ Reviews), then sends plain helpers, one per item, in parallel. Use the `general-purpose` agent type with no model or effort setting. The first line of each kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the brief, the input files, the exact output folder, the target locale and what done looks like.
- No persona is dispatched for brand visuals.

## Pick the job

| The request | Playbook |
|---|---|
| A still: an image, an edit, an icon set, a pattern, a diagram-style graphic, a restored photo, or a frame pulled from a video for use on its own | [playbooks/images.md](playbooks/images.md) |
| Anything that moves: a reel, an ad cut, an animated logo, lower thirds, title cards, captions, a looping web hero video, a finishing spec | [playbooks/motion.md](playbooks/motion.md) |

When motion needs source stills that don't exist yet, run the images playbook first.

## Studio rules

These hold on every brand-visuals job.

- **Brief first.** Ask for the platform, the audience and the brand context before generating anything. For motion, confirm the six intake points in the motion playbook. A thin brief gets one clarifying question, not a guess.
- **Images through nanobanana only.** Image generation runs through Gemini CLI with the nanobanana extension, never another method. Never call a Higgsfield tool; Higgsfield work is `ai-film`'s, and it is prompts only.
- **Where files go.** Inside a project, files go to the project's `02 Working/` folder. With no project: the active chat's `outputs/` folder, else `Workspace/Inbox/`. nanobanana saves to `./nanobanana-output/` under the folder it runs from, and the shell's working folder can reset between commands. So every run is one command that moves into the destination first, `cd "<destination>" && gemini …`, never a run from the vault root. After each run, check that no `nanobanana-output/` folder appeared at the vault root; if one did, move its files to the destination and delete it. Nothing goes to `03 Deliverables/` before the QA Gate.
- **Log every generation run.** Record the tool, the prompt, the seed and settings, an assessment of the output and the note for the next iteration. Save the log beside the outputs. A run without a log is lost learning.
- **One variable at a time.** When iterating, change one thing (prompt, seed, tool or setting) and say which.
- **Words come from the `copywriting` skill.** On-screen text, titles, voiceover scripts and captions come from the `copywriting` skill. Never write them here.
- **Work inside the brand system.** Colour, type and motion feel follow the client's brand guidelines and the visual direction from the `visual-direction` skill where one exists.
- **Locale.** Notes and chat prose follow the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in each helper kickoff. Prompt text inside a code block is written for the model, not translated.
- **No invention.** A missing brand reference, platform, copy line or export target is a question for the user.

## Out of scope

- Narrative-film stills (character face locks, outfits, character sheets, scene plates) and any video made on Higgsfield, including AI-generated hero, TVC and product-ad video: the `ai-film` skill.
- Copy, scripts and on-screen text: the `copywriting` skill.
- Content strategy and the editorial calendar: the `content-strategy` skill.
- Brand architecture and positioning: the `brand-strategy` skill.
- Embedding video or images in a site, and CMS work: the `webflow` skill. This skill delivers the files and names the handoff.
- A request better served by another tool: suggest it. A flowchart is a Mermaid diagram; a layout is Figma; a quick social template may be Canva.

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief.

- **What counts in this field.** A foundation piece is a visual direction, or a prompt library entry for a recurring brand look, that later assets are built on. A regulated claim is compliance-sensitive output: an image or cut that makes a legal, financial or health claim or promotes a regulated product. This list never adds or removes a review.
- **Where the brief names Checkpoint A**, it comes before the first generation run or build and covers: for images, the prompt shape and why; for motion, the lane, the tool choice and the prompt or build approach, plus any reading of an unclear brief.
- **Where the brief names Checkpoint B**, it covers: for images, alt text, filenames and whether the picks match the brief's mood; for motion, the export specs, the prompt log and the handoff package. On client work the QA Gate follows the finished work.
- Client-facing or compliance-sensitive output goes through the QA Gate before it moves to `03 Deliverables/`.
