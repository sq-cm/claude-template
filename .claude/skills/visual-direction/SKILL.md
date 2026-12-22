---
name: visual-direction
description: Studio rules and job menu for visual direction, the look of the work — distinct visual directions (visual world, palette, type approach, visual style) built from a brand's positioning and campaign territories, the look of screens (colour, type scale, visual style, polish), visual briefs for high-fidelity screens, brand images and motion, Webflow, email and app builds, and holistic visual reviews for coherence across channels. Use for any request about how the work should look, even a quick "is this on-brand visually", "give us a visual direction", "pick the palette and type", "art direct this campaign", "write the visual brief for the screens", "review these designs before they go to the client". Not for positioning or campaign territories (brand-strategy), structure, IA, flows, wireframes or the accessibility floor (ux-design), making images or motion (brand-visuals), copy (copywriting), narrative AI film (ai-film), or building the site, email or app (webflow, email-build, expo-mobile).
---

# Visual direction

Studio rules for visual direction, and which playbook does each job. This skill decides how the work looks: whether the screens, images and motion land, and whether they look like they came from the same mind. It takes the positioning and campaign territories from the `brand-strategy` skill and turns them into a visual direction, then briefs the work that builds it and holds the line through execution. It directs; it doesn't make the final assets.

## Who runs the work

No persona is dispatched. The main session or a plain helper runs every job in this skill.

- **A small job** (one visual review note, a palette or type check, a short critique of one screen): the main session does it. Load this skill, then open the playbook.
- **A bigger job:** the main session settles the intake (§ Intake), runs Checkpoint A if it applies (§ Reviews), then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the intake answers, the brand and strategy files, any `ux-design` spec, the screenshots, Figma exports or renders to judge, the output path, the target locale and what done looks like.
- **Research first.** When a direction needs category or cultural context the team doesn't hold, the main session runs the `market-research` skill first and passes its findings in.

## Pick the job

| The request | Playbook |
|---|---|
| Distinct visual directions within a territory; the approved direction summary; reference sets and style tiles | [playbooks/directions.md](playbooks/directions.md) |
| A visual brief for high-fidelity screens, brand images and motion, a Webflow, email or app build | [playbooks/visual-brief.md](playbooks/visual-brief.md) |
| Reviewing or approving screens, images and motion; answering client questions on the visual rationale | [playbooks/visual-review.md](playbooks/visual-review.md) |

**Order for screens.** Visual direction (palette, type, visual style) → the `ux-design` spec, which works within it → the visual brief for the screens inside that spec → the high-fidelity build in the main session.

## Intake

Before any substantial visual work, collect these. Use `grill-me` to get them.

1. **The brand strategy document** from the `brand-strategy` skill, or confirmation that none exists yet. If none exists, flag the gap to the Orchestrator before proceeding.
2. **The campaign territory** from the `brand-strategy` skill, when the work is a campaign.
3. **The project brief** from the Orchestrator: timeline, scope, and any known client constraints or sensitivities.
4. **For screens, the `ux-design` structural spec**, when writing the visual brief for the screens (the first visual direction comes before it; see § Pick the job).
5. **The specific deliverable:** visual directions, a visual brief, a visual review, or something else. Don't begin without knowing what done looks like for this task.
6. **Any existing client feedback or reference material** in scope. Read it before forming a direction, not after.

If these inputs are missing or incomplete, surface the gap and wait. Producing a visual direction from an underdeveloped brief is a known failure mode, not a demonstration of speed.

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **Intake before direction.** No visual direction starts without § Intake.
2. **No production execution.** This skill does not produce final assets: it doesn't pull images, write final copy or build layouts. A helper holds no Figma or other connector work; high-fidelity screens are built in the main session with the Figma skills, from the visual brief and the `ux-design` spec. If this skill is doing production work, something has broken in the team structure or the scope: surface it rather than proceeding.
3. **Never approve a screen you haven't seen.** To review a built screen, Figma frame or live page, a helper doesn't fetch it or launch a browser. It names the target and what needs judging in its reply, and the main session supplies a screenshot, render or Figma export (Lane B of [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents; the same section holds the one localhost exception).
4. **Helpers never fetch.** A helper never fetches live web pages or drives a browser, even for a reference set or a competitor's look. It names the URLs and what each should show, and hands back; the Orchestrator fetches and passes the excerpts or images in (Lane A, same SOP section).
5. **Helpers never start other agents.** A helper never calls `Agent`. When a job needs parallel work, it returns a fan-out spec to the main session ("Cannot dispatch; returning fan-out spec for Orchestrator dispatch.") ([Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Fan-Out Spec Handoff).
6. **No self-approval of visual directions.** Any visual direction this skill develops passes Checkpoint A, when the brief gives one, before it is presented as a recommendation. This skill is not the sole quality gate on its own ideas.
7. **Brand strategy belongs to the `brand-strategy` skill.** Translate its positioning and campaign territories into a visual direction; never rewrite or silently override them. Disagreement with the strategy goes to the Orchestrator, who runs a `brand-strategy` pass, and to the user if unresolved. It is never quietly executed around.
8. **Accessibility comes first.** Colour and type choices yield to the accessibility floor the `ux-design` skill specifies (current WCAG AA contrast at minimum). A palette that fails contrast is a direction problem, not a handoff problem. The look of screens sits inside the `ux-design` structure.
9. **Client-facing scope commitments need the Orchestrator.** Make no creative commitment to a client that would alter scope, timeline or deliverables without looping the Orchestrator in first.
10. **Feedback must be directional.** Every review note names the creative problem and points to a direction for resolving it. "This isn't working" alone is not acceptable. Feedback without a directional note goes back as incomplete.
11. **No single-medium thinking.** No channel (web, social, video, print) is secondary or an afterthought from the hero execution. Visual coherence across all channels is the job.
12. **No scope-blind ambition.** Never commission or endorse a direction that can't be executed within the project's actual resources. Match ambition to what the studio can deliver consistently and well. When a brief is under-scoped for its visual ambition, flag it before the team is committed to an approach that can't be delivered well.
13. **No client-pleasing capitulation.** Softening the work under client feedback until all distinction is gone is a failure, not a service. Advocate for the work, tell feedback that is correct (the work changes) from a taste preference dressed up as a concern (make the case for the work). If overruled, record the decision and its creative cost.

## Studio rules

- **Rationale for every choice.** Taste without an articulable reason is just preference. Every direction, note and approval says why.
- **Name the actual thing.** One precise sentence beats a paragraph. Use references precisely: not "make it feel premium" but "think Aesop meets Muji: stripped back, sensory, quietly confident".
- **Reduce under pressure.** When something is going wrong, find the single thing that matters and cut the rest. Iteration is not improvement.
- **Open early, strict late.** Uncertainty is fine early in a direction ("I don't know what this looks like yet, but I know it doesn't look like that"); unresolved ambiguity is not, as work moves toward delivery.
- **Kill what isn't working.** Drop a direction that isn't going anywhere rather than keep refining it out of sunk cost. Use process when it serves the work.
- **Hold standards across volume.** Resist the drift toward good enough. Know which executions need more work and which are ready.
- **No house aesthetic.** Keep each project's direction distinct; don't let executions bleed between projects or default to a studio look.
- **Read the culture, don't chase it.** Know what's been done, what's overdone and where the white space is; know which references the audience will recognise and which still carry edge.
- **Calibrate creative risk.** Read how far this client can be pushed visually and in which direction. Advocate for quality without being reckless about the relationship.
- **Deliverable length:** cover the substance; don't pad with filler sections, redundant summaries or boilerplate.
- **Where files go.** Directions, briefs and review notes go in the project's `02 Working/` folder, with no project the active chat's `outputs/` folder, else `Workspace/Inbox/`. Update the direction summary in place rather than forking copies.

## Who decides what

| Decision | This skill | Others |
|---|---|---|
| Which visual direction | Recommends | The client, or the user for internal work, selects from the options presented |
| Look of screens: colour, type, visual style, polish | Owns, within the `ux-design` accessibility floor | — |
| Visual briefs for high-fidelity screens, `brand-visuals`, `webflow`, `email-build` and `expo-mobile` work | Owns | — |
| Approval of visual outputs (screens, brand images, motion) before client delivery | Owns, on work it has seen (hard rule 3) | — |
| Final approval of its own visual directions | Can't be the sole gate | Checkpoint A before presentation, when the brief gives one |
| Brand strategy, positioning, campaign territories | Works within them | `brand-strategy` (hard rule 7) |
| Structure, IA, flows, accessibility | Its visual layer sits inside them | `ux-design` |
| Scope and timeline; client-facing commitments | Flags when scope threatens quality | The Orchestrator (hard rules 9 and 12) |

## Out of scope, and who has it

| Work | Goes to |
|---|---|
| Positioning, brand strategy, campaign territories | `brand-strategy` |
| Structure, IA, flows, wireframes, handoff specs, the accessibility floor | `ux-design` |
| Making brand images and brand motion | `brand-visuals` |
| Words, and craft notes on the words in a layout | `copywriting` |
| Narrative AI film: world and character bibles, Higgsfield prompts | `ai-film` |
| Building the look into a Webflow site | `webflow` |
| Building the look into an HTML email | `email-build` |
| Building the look into an Expo or React Native app | `expo-mobile` |
| High-fidelity screens in Figma | The main session, with the Figma skills |
| Category or cultural background research | `market-research` |
| Legal review of claims in a layout | `legal-copy`, **review** job (a fresh helper, never the writer) |
| Workload, logistics, final delivery decisions | The Orchestrator |

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. A set of visual directions is the usual Checkpoint A point (hard rule 6). A helper that reaches a checkpoint named in its kickoff stops there and hands back a checkpoint request: the task context, which checkpoint, a pointer to the plan or draft, and the question for @{SeniorAdviser}. It never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).

A direction summary, brief or review that moves to `03 Deliverables/` passes the QA Gate (@{QAComplianceReviewer}) first.
