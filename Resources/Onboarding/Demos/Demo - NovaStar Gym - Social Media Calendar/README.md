# NovaStar Gym — Social Media Calendar

## What this is
A 4-week social media calendar for a gym client. Week 1 is fully planned. Weeks 2–4 are skeleton frames you need to fill.

## Learning objectives
- How the Orchestrator routes to the Content Strategist then the `social-publishing` skill then the `brand-visuals` skill (visual AI prompts)
- How the `brand-visuals` skill's image prompt format works — embedded alongside post copy
- How a structured calendar deliverable is assembled from multiple contributors
- The Project Manager's role in tracking a multi-week deliverable

## What's already done
- Client brief (01 Briefs/)
- The Content Strategist's content strategy notes (pillars, tone, posting rhythm)
- Week 1: 5 posts fully written with copy + the `brand-visuals` skill's image prompts

## What you need to complete
1. Open `02 Working/social-calendar.md`
2. Complete Weeks 2, 3, and 4 (dates + platforms filled; copy and image prompts empty)
3. Follow Week 1 as your format template
4. When the calendar is finished in `02 Working/`, ask the Orchestrator for final QA. Once any Checkpoint B that applies is done, the Orchestrator dispatches the QA Compliance Reviewer to review the finished calendar.
5. If the reviewer returns FLAGGED, revise the calendar and resubmit it. If it returns BLOCKED, resolve the blockers and resubmit.
6. When the reviewer returns PASS, the Project Manager records it in `02 Working/tate-delivery-tracker.md`. The verdict is not written into the calendar itself.
7. Move the reviewed calendar, unchanged, to `03 Deliverables/Social Media Calendar — NovaStar Gym.md`

## How to start
Tell the Orchestrator: *"Continue the NovaStar Gym social calendar — I need Weeks 2 through 4."*

**Work in a copy.** Before any work, the Orchestrator copies this folder into `Workspace/Projects/` (`cp -R "Resources/Onboarding/Demos/Demo - NovaStar Gym - Social Media Calendar" Workspace/Projects/`, skipped if `Workspace/Projects/Demo - NovaStar Gym - Social Media Calendar/` already exists). Every path in "What you need to complete" means the copy, not this folder.

The Orchestrator will route to the `social-publishing` skill (copy) and the `brand-visuals` skill (visual prompts) in sequence.

## Note on the image prompts
Each post needs an image prompt in the `brand-visuals` skill's format:
```
**Visual prompt (`brand-visuals`):** [Subject]. [Style/mood]. [Colour palette]. [Composition note]. Aspect ratio: [1:1 or 9:16].
```
See Week 1 for examples.
