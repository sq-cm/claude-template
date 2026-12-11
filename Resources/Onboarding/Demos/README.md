# Onboarding Demos

Five half-finished sample projects for learning the system by doing. Each demo teaches a different workflow layer.

To start a demo, run `/onboard` and follow Step 12, or copy the prompts from `.claude/commands/onboard.md`.

## Index

| # | Demo | Teaches |
|---|------|---------|
| 1 | `Demo - Bloom Bakery - SEO Audit/` | Standard audit pipeline: Orchestrator → SEO Specialist → QA Compliance Reviewer → Deliverables |
| 2 | `Demo - Meridian Law - Homepage UX Review/` | Cross-functional handoff: UX/UI Designer + Copywriter + QA Compliance Reviewer, multi-file report assembly |
| 3 | `Demo - NovaStar Gym - Social Media Calendar/` | Multi-specialist creative: Content Strategist → `social-publishing` skill → `brand-visuals` skill, calendar format |
| 4 | `Demo - Thornwood Coffee - Brand Copywriting/` | **Core orchestration mechanic**: Senior Adviser Checkpoint A + B, repo consultation |
| 5 | `Demo - Velora Studio - Hire Paid Media Specialist/` | **Full hiring pipeline**: Orchestrator gap → Senior Researcher brief → HR Lead persona → roster update |

Each demo has its own `README.md` with learning objectives and completion steps.

Demos are teaching fixtures, not real client work, and the files here belong to the template. Never work in them directly: before a demo starts, the Orchestrator copies its folder into `Workspace/Projects/` (for example `cp -R "Resources/Onboarding/Demos/Demo - Bloom Bakery - SEO Audit" Workspace/Projects/`, skipped if the copy already exists) and all work happens in the copy. `Workspace/Projects/` is git-ignored, so the template stays clean and `/update` keeps working. For real projects, create a folder under `Workspace/Projects/` following the [Project Folder SOP](../../SOPs/Project%20Folder%20SOP.md).

Already worked in an original demo folder? Copy that folder into `Workspace/Projects/` to keep your work, then put the template's version back with `git checkout -- "Resources/Onboarding/Demos/<demo folder>"` and delete any new files `git status` still lists inside it. The hiring demo also wrote outside its folder: copy anything you want to keep from `.claude/agents/paid-media-specialist.md` and `Resources/Research/paid-media-specialist-brief.md` into your `Workspace/Projects/` copy, then delete both files and restore the name map with `git checkout -- Vault/Memory/theme-name-map.md`.
