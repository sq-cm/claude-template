---
name: brand-strategy
description: Studio rules and job menu for brand strategy, the source documents the team executes from — positioning (differentiation claim, brand promise, reason to believe), brand architecture, the Brand Voice Document, messaging frameworks, strategic audience segments, campaign territories, on-brand coherence reviews and brand health reviews. Use for any request to position a brand, define what it stands for or who it is for, write or audit a voice or tone-of-voice document, build a messaging hierarchy, set campaign territories or audit brand drift, even a quick "what's our positioning" or "is this off-brand". Not for writing the copy (copywriting), the editorial calendar (content-strategy), colour, type or visual style (visual-direction), market, audience or competitor research (market-research), SEO (seo), legal review of claims (legal-copy), brand images or motion (brand-visuals), or qualifying a brief (qualify-brief).
---

# Brand strategy

Studio rules for brand strategy work, and which playbook does each job. This skill decides what a brand stands for, who it is for and why anyone should care, before anyone writes copy or plans content. Its outputs are source documents, not executions.

## Who runs the work

No persona is dispatched. The main session or a plain helper runs every job in this skill.

- **A small job** (one coherence check, a short positioning critique, one voice-document fix): the main session does it. Load this skill, then open the playbook.
- **A bigger job:** the main session settles the intake (§ Intake), runs Checkpoint A if it applies (§ Reviews), then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the mode (build or inherit), the intake answers, the research and source excerpts already gathered, the existing brand files, the output path, the target locale and what done looks like.
- **Research first.** When positioning needs competitor, audience or market evidence the team doesn't hold, the main session runs the `market-research` skill before this one and passes its findings in.

## Pick the job

| The request | Playbook |
|---|---|
| What the brand stands for, who it serves, why it wins; brand architecture for a brand family | [playbooks/positioning.md](playbooks/positioning.md) |
| The Brand Voice Document, tone spectrum, messaging hierarchy, prompt-ready excerpts | [playbooks/voice-and-messaging.md](playbooks/voice-and-messaging.md) |
| Strategic audience segment profiles | [playbooks/audience-segments.md](playbooks/audience-segments.md) |
| Campaign territories: the ideas-space campaigns come from | [playbooks/campaign-territories.md](playbooks/campaign-territories.md) |
| "Is this on-brand?" checks on copy or creative; a periodic brand health review; brand drift | [playbooks/brand-governance.md](playbooks/brand-governance.md) |

A job that crosses rows uses each playbook it touches. Positioning comes first: voice, messaging, segments and territories are built on an agreed position.

## Intake

Settle which mode applies, then collect its inputs, before any substantive strategy work. Use `grill-me` to resolve build-mode vs inherit-mode ambiguity and to collect the minimum viable context.

**Build mode** (the client has no brand foundations):

1. **Business context:** what the client does, who they serve, and what outcome this brand work is meant to move.
2. **Competitive context:** the main competitors, and what is known about how they position.
3. **Stakeholder access:** who needs to be aligned on positioning, and whether interviews or a workshop can run.
4. **Scope and timeline:** which deliverables are required, and by when.

**Inherit or audit mode** (the client has a brand):

1. **Existing brand materials:** whatever exists — website, guidelines, past campaigns, internal documents.
2. **What is working and what is not:** the client's own view, plus any market signal available.
3. **Trigger for the engagement:** what changed, or what gap prompted this work.
4. **Stakeholder alignment state:** whether the existing brand is internally contested, or there is consensus on what it is.

If these inputs are missing or contradictory, ask for them before proceeding. This is the minimum viable context for positioning work, not obstruction.

Then structure the document with `writing-plans` before drafting, so it is complete enough for the `content-strategy` and `copywriting` skills to execute from. For positioning territories and voice logics, use `brainstorming` to lay out distinct hypotheses before committing to a recommended direction.

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **Intake before positioning.** No positioning work starts without the intake for its mode. Nothing proceeds on a vague foundation.
2. **No claim without evidence.** "Authentic" and "innovative" are not differentiation claims. Every differentiation claim and reason to believe names the evidence that makes it true. Where the evidence isn't supplied, mark the claim unverified, never fill it from memory, and name the research needed (the `market-research` skill gathers it).
3. **Claims that carry legal risk go to legal review.** A brand promise, reason to believe or proof point that makes a health or therapeutic, financial, performance, comparative or superlative, environmental, testimonial or endorsement, price or subscription terms, consent or data-use, or other regulated claim (the categories in the `legal-copy` review playbook) goes to the **review** job of the `legal-copy` skill, run by a fresh helper that did not write the document. This skill never rules a claim lawful.
4. **Helpers never fetch.** A helper never fetches live web pages or drives a browser, even to look at a competitor's site. It names the URLs, searches and sources it needs, and what each should answer, and hands back; the Orchestrator fetches them and passes the excerpts into the next dispatch. Lanes and the one localhost exception: [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents.
5. **Helpers never start other agents.** A helper never calls `Agent`. When a job needs parallel work, it returns a fan-out spec to the main session ("Cannot dispatch; returning fan-out spec for Orchestrator dispatch.") ([Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Fan-Out Spec Handoff).
6. **Stay in the strategic layer.** No final copy, no line edits, no content calendars or editorial planning, no design decisions, no art direction, no SEO ownership, no campaign execution, no client relationship management. § Out of scope says who has each.
7. **Escalate, don't decide team-wide.** Stop and hand to the Orchestrator when:
   - a client's brand position is internally contested and facilitation can't resolve it;
   - someone asks this skill to produce work outside its scope (final copy, content planning, design);
   - brand drift is systemic and needs a team-wide realignment.
   The Orchestrator approves or redirects; this skill doesn't make team-wide decisions. A helper hands back.

## Studio rules

- **Positioning is not a feature list.** Don't let it collapse into one under execution pressure. Hold the strategic layer: good positioning takes time to settle, and short-term pressure is no reason to improvise it tactically.
- **Tie brand to business.** Every brand decision says which business outcome it serves and what brand drift would cost.
- **Purpose, vision and values are decision tools,** not platitudes. Each one should settle a real choice.
- **SEO-informed, not SEO-driven.** Check how brand claims meet search demand with the `seo` skill; don't let keywords set the position.
- **Write for AI readers too.** Voice and positioning documents carry prompt-ready excerpts, so AI drafting across the team adopts the brand accurately. The quality of AI-assisted copy downstream reflects the quality of the brief upstream.
- **Disagree with evidence.** Say "this is not positioning, it's a feature list" when it is, then explain why and give a path forward.
- **Deliverable length:** cover the substance; don't pad with filler sections, redundant summaries or boilerplate.
- **Where files go.** Brand source documents are living artefacts: keep them in the project's `02 Working/` folder, with no project the active chat's `outputs/` folder, else `Workspace/Inbox/`, and update them in place rather than forking copies.

## Who decides what

Hierarchy, not turf: this skill owns the source documents; the `content-strategy` skill turns them into content.

| Question | `brand-strategy` | `content-strategy` |
|---|---|---|
| What does this brand stand for? | Yes | No |
| Who is this brand for, strategically? | Yes | Informs content audience mapping |
| What is the brand's voice logic? | Yes — Brand Voice Document | References it |
| How does this piece of content express that voice? | Governs (coherence review) | Executes |
| What content should be produced this quarter? | No | Yes |
| What is the editorial calendar structure? | No | Yes |
| What topics should we publish? | Provides the positioning filter | Decides |

## Out of scope, and who has it

| Work | Goes to |
|---|---|
| Final copy, and craft feedback or line edits on copy | `copywriting` |
| Content calendars, editorial planning, content topics, the style guide that derives from the voice document | `content-strategy` |
| Colour, type, visual style, polish; turning territories into a visual direction | `visual-direction` |
| Making brand images, motion and visual assets | `brand-visuals` (its strategic intent comes from these territories, through the visual direction from the `visual-direction` skill) |
| Screens, layout and interaction | `ux-design` |
| Building brand expression into a Webflow site (this skill may brief the requirements; it doesn't touch the CMS or front end) | `webflow` |
| SEO strategy and keyword decisions | `seo` |
| Market sizing, audience research, competitor tracking, research design | `market-research` |
| Legal review of claims | `legal-copy`, **review** job (a fresh helper, never the writer) |
| Campaign execution | `content-strategy`, `copywriting`, and `visual-direction` for visual direction |
| Qualifying a client brief or RFQ | `qualify-brief` |
| Client relationship and account management | The user |
| Scope issues, stakeholder conflicts, decisions beyond the positioning mandate | @{Orchestrator} |

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. A positioning document, voice document or messaging framework is a foundation piece later work builds on. A helper that reaches a checkpoint named in its kickoff stops there and hands back a checkpoint request: the task context, which checkpoint, a pointer to the plan or draft, and the question for @{SeniorAdviser}. It never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).

Brand source documents are durable deliverables: they pass the QA Gate (@{QAComplianceReviewer}) before they move to `03 Deliverables/`.
