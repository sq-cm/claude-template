---
name: ai-film
description: Studio rules and job menu for AI-film work on Higgsfield — world and character bibles, character and location reference stills, video prompts (Seedance, MAGI-2, Happy Wan, Genjutsu), and continuity checks. Use for any AI-film, AI-cinema or Higgsfield prompt request — "lock a character", "world bible", "scene plate", "shot list", "Seedance prompt", "continuity check" — before loading castkit, scenecraft, shotcaller, magicut, happydirector, motiondojo, voicesheet or story-bible-builder. Not for filmed or edited video, or commercial brand images that feed a marketing channel.
---

# AI film

This skill holds the studio's own rules for AI-film work and says which skill does each job. The prompt grammar lives in the upstream skills named below. They are kept byte-identical to their source, so a studio rule never goes into one of them; it goes here.

## Who runs the work

- **One prompt, one document or one check:** the main session does it itself. Load this skill, open the playbook for the job, then load the upstream skill it names.
- **A batch** (several characters, several shots, a whole sequence): the main session sends plain helpers, one per item, in parallel. Where an item needs a pre-prompt check, show the user the checks first, get their approval for each named item, and put the approved details in that item's kickoff. Use the `general-purpose` agent type with no model or effort setting. The first line of each kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the item, the input files, the exact output path, the target locale and what done looks like.
- No persona is dispatched for AI-film work.

## Pick the job

| The request | Playbook | Skills it uses |
|---|---|---|
| A story or canon document before any production exists; a world bible, character bible, reference index, shot spec or schematic map for a live production | [playbooks/world-bible.md](playbooks/world-bible.md) | `story-bible-builder`, templates in `references/` |
| A character: face, hair or markings, outfit, character sheet, speaking voice reference | [playbooks/characters.md](playbooks/characters.md) | `castkit`, then `voicesheet` |
| A location, scene plate, coverage set, or first frame for a video shot | [playbooks/locations.md](playbooks/locations.md) | `scenecraft` |
| A video prompt | [playbooks/video-prompt.md](playbooks/video-prompt.md) | `shotcaller`, `magicut`, `happydirector`, `motiondojo`, `seedance-bilingual-director` |
| A check before stills go to video (the paperwork, then each still against its locked references), or a render that came back wrong | [playbooks/continuity-check.md](playbooks/continuity-check.md) | the skill that wrote the prompt |

A full production runs them in that order: bible, characters, locations, continuity check (paperwork, then image check), video prompts.

## Studio rules

These hold on every AI-film job, on top of whatever the upstream skill says.

- **Prompts only.** The output is text. A person pastes it into Higgsfield with the references attached. Never run a generation, upload a reference or call a Higgsfield tool.
- **Where files go.** Inside a project, every file is saved to the project's `02 Working/` folder. With no project: the active chat's `outputs/` folder, else `Workspace/Inbox/`. A save path an upstream skill names (such as `/mnt/user-data/outputs/`) is replaced by this rule. Nothing goes to `03 Deliverables/` before the QA Gate.
- **Locale.** Documents and chat prose follow the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in each helper kickoff; a helper never looks it up itself. Text inside a prompt's code block stays exactly as the upstream skill writes it.
- **Brand names.** Describe garments, products and vehicles by what is visible. A real brand name goes into a prompt only when the user supplies it and either confirms the rights or accepts the risk.
- **Names.** A character's name carries no identity in a prompt, so describe the character instead. The exception is a saved Higgsfield asset: use an Element handle or a trained character's name exactly as the user gives it.
- **No invention.** A missing wardrobe detail, marker, handle, runtime or scene element is a question for the user, never a guess.
- **Wait at the check.** Each upstream skill shows a pre-prompt check. Wait for the user's answer before writing the prompt. A small change to an approved prompt skips the check.
- **Continuity gaps stop the shot.** If a reference or rule is missing mid-production, stop, fix the bible or build the reference, then carry on. A still that has not passed the image check (`playbooks/continuity-check.md`) does not go to video.

## What is not AI-film work

- Commercial brand images for a marketing channel (thumbnails, social creative, ad images) go to the `brand-visuals` skill.
- Filmed or edited video, social reels, motion graphics and post-production go to the `brand-visuals` skill.
- An AI-generated hero, TVC or product-ad video made on Higgsfield is AI-film work: use `playbooks/video-prompt.md`.

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. What counts as a foundation piece in this field: a world or character bible, or a prompt library for a sequence, that later prompts are built on. A single prompt or a small revision is not one. This list never adds or removes a review.
