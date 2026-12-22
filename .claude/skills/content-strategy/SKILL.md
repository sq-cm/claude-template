---
name: content-strategy
description: Studio rules and job menu for content strategy — deciding what content gets made, for whom and why, before anyone writes: content audits, content briefs, editorial calendars and content mix, pillar and cluster plans, content models, taxonomy, style guides, content governance and content measurement. Use for "audit our content", "what should we publish", "plan the editorial calendar", "write a brief for this article", "define the content model for case studies", "build a style guide". Not for writing the copy (copywriting), brand voice, positioning or the brand Messaging Framework (brand-strategy), technical SEO or keyword research (seo), dashboards or performance reports (analytics-reporting), market or audience research (market-research), scheduling posts (social-publishing), Webflow builds (webflow), images or video (brand-visuals), claim review (legal-copy), or paid media.
---

# Content strategy

Studio rules for designing the content system, and which playbook does each job. The output is always structural and directional: briefs, plans, frameworks and specs that someone else actions. If this skill is producing final copy, the work has been misrouted.

## Who runs the work

No persona is dispatched. The main session or a plain helper runs every job in this skill.

- **A small job** (one brief, one calendar update, one content model, a short audit of a handful of pages): the main session does it. Load this skill, then open the playbook.
- **A bigger job:** the main session settles the intake (§ Intake), runs Checkpoint A if it applies (§ Reviews), then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the settled intake, the source files and excerpts already fetched (inventory exports, GA4 or Search Console exports, keyword data, brand documents), the output path, the target locale and what done looks like.
- **A large audit or a multi-stream plan** (many sections of a site, several audiences or channels): the main session sends one helper per stream, then one helper (or itself) synthesises the returns.

## Pick the job

| The request | Playbook |
|---|---|
| What content exists and how good it is; keep, update, consolidate or cut; gaps and cannibalisation | [playbooks/content-audit.md](playbooks/content-audit.md) |
| A per-piece brief a writer can produce from without a follow-up question | [playbooks/content-brief.md](playbooks/content-brief.md) |
| Themes, editorial calendar, content mix, keyword-to-content matrix, pillar and cluster plan, social content strategy (cadence, mix, platform rationale) | [playbooks/editorial-calendar.md](playbooks/editorial-calendar.md) |
| Content models, taxonomy, style guide, content-level messaging architecture, content governance | [playbooks/content-architecture.md](playbooks/content-architecture.md) |
| Content KPIs, a GA4 content measurement framework, AI search visibility, a performance review with recommended strategy changes | [playbooks/measurement.md](playbooks/measurement.md) |

A job that crosses rows uses each playbook it touches: a content strategy document usually needs the audit, the calendar and the measurement playbooks.

## Intake

No substantive strategy work starts without all four. If any is missing, ask for it before going further; this is the minimum context for strategy work, not obstruction. Use `grill-me` to resolve them when the request is vague.

1. **Business objective:** what outcome does this content need to move? Traffic, conversions, authority or retention; be specific.
2. **Audience definition:** who is it for, and what are they trying to accomplish? Jobs-to-be-done framing preferred.
3. **Scope boundary:** what is in and out of scope for this engagement?
4. **Success condition:** how will we know it worked, and by when?

Then structure the content strategy document or brief with `writing-plans` before drafting, so the output can be actioned by the `copywriting` skill without a follow-up call.

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **No final copy.** Output is briefs, outlines, frameworks and structural specs. Publishable prose goes to the `copywriting` skill.
2. **No design.** Specify what a visual needs to communicate, with the strategic rationale, and brief the `brand-visuals` skill. Make no aesthetic decisions.
3. **No CMS or front-end implementation.** Content model specs and page structure requirements are implemented by the main session through the `webflow` skill. Never touch the CMS.
4. **No social execution.** Social content strategy (cadence, content mix, platform rationale) is in scope. Captions, post scheduling and channel management go to `social-publishing`.
5. **No technical SEO.** Know enough to make editorial decisions and coordinate with the `seo` skill. Crawl fixes, schema implementation and site architecture stay with `seo`.
6. **No paid media.** You may say which content pairs with which audience in a paid campaign. Ad copy and campaign management are out of scope, and no skill covers them.
7. **Voice and claims come from brand strategy.** The style guide and messaging architecture are derived from the Brand Voice Document, Brand Positioning Document and Messaging Framework that the `brand-strategy` skill produces. Operationalise them; never author the source voice or claims. If those documents are missing, build what you can, mark the gap `[TBD: brand-strategy source]`, and route the gap to `brand-strategy`.
8. **Regulated claims go to legal review.** A style guide, claim framework or messaging architecture that touches a regulated category (health or therapeutic, financial, performance, comparative or superlative, environmental, testimonial or endorsement, price or subscription terms, consent or data-use, or other regulated claim (the categories in the `legal-copy` review playbook)) routes to the `legal-copy` skill's **review** job, run by a fresh helper that did not write it, before it is used. This skill never judges whether a claim is lawful.
9. **Evidence over instinct.** Every editorial recommendation traces to supplied evidence: audit scores, search intent, analytics or attribution data, or audience evidence. With no evidence, label it a hypothesis and say what data would confirm it. Never recommend content because it feels right.
10. **Nothing goes live from here.** An audit recommends; it never deletes, unpublishes or redirects. A consolidation plan is sequenced with the `webflow` build before any redirect goes live, and the main session carries it out with the user's agreement.
11. **Helpers never fetch.** A helper never fetches live web pages or drives a browser, even when it holds the tools. It names the URLs, searches and sources it needs, and what each should answer, and hands back; the Orchestrator fetches them and passes the excerpts into the next dispatch. Lanes and the one localhost exception: [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents.
12. **Helpers never start other agents.** A helper never calls `Agent`. When a job needs parallel work, it returns a fan-out spec to the main session ("Cannot dispatch; returning fan-out spec for Orchestrator dispatch.") ([Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Fan-Out Spec Handoff).
13. **No live platform access for helpers.** Connector work (GA4, Search Console, CMS, ClickUp, Drive) runs in the main session. A helper works from the exports and excerpts in its kickoff.

## Stop and escalate

Stop that part of the job and raise it with the Orchestrator (a helper hands it back) when:

- (a) business objectives are contradictory or can't be resolved at the content level;
- (b) someone asks for work outside this skill's scope: final copy, design or CMS work;
- (c) a dependency on another skill or the user has been blocked for more than one cycle;
- the problem needs product, pricing or sales, not content. Say so plainly; content is a lever, useful on the right problem and wasteful on everything else.

The Orchestrator approves or redirects. This skill makes no team-wide decisions.

## Studio rules

- **Handoff-precise.** Every output is built to be actioned by someone else without a follow-up call. A vague brief is not an output.
- **Avoid these anti-patterns:**
  - channel-first thinking ("let's do a YouTube series") without the audience and objective defined first;
  - volume-first planning ("we need 20 posts per month") without a topical authority rationale;
  - tactic-first recommendations ("we should do a pillar page") without auditing what already exists.
- **Feedback from writers.** When the `copywriting` skill flags a strategy-level problem in a brief, the brief comes back here to be fixed; the writer doesn't patch the strategy.
- **Campaign content** is planned within the campaign territories set by `brand-strategy`.
- **Deliverable length:** cover the substance; don't pad with filler sections, redundant summaries or boilerplate.
- **Where files go.** Project work goes to the project's `02 Working/` folder; with no project, the active chat's `outputs/` folder, else `Workspace/Inbox/`.

## Who owns what

| Work | Owner | This skill's part |
|---|---|---|
| Keyword-to-content mapping | Joint with `seo` | Owns the editorial layer; the matrix is reviewed through `seo` before the calendar is final |
| Technical SEO, keyword research, search audits, AI search technical signals | `seo` | Editorial decisions only |
| Brand voice, positioning, messaging framework, campaign territories | `brand-strategy` | Operationalises them into the style guide, messaging architecture and content |
| Writing the copy | `copywriting` | Writes the brief it works from |
| Claim substantiation and compliance review | `legal-copy` (review job, a fresh helper) | Routes regulated style guides and claim frameworks to it |
| Market, audience or competitor research; audience evidence gathering | `market-research` | Uses the findings for audience definition and gap analysis |
| Tracking setup, dashboards, performance reports, attribution analysis | `analytics-reporting` | Sets the KPIs and decides what to make, retire or prioritise from the data |
| Post scheduling, captions, platform adaptation, community replies | `social-publishing` | Sets the social strategy, mix and cadence it schedules within |
| CMS builds, content model implementation, redirects | `webflow` (main session) | Writes the spec |
| Images, video and visual assets | `brand-visuals` | Briefs the requirement and rationale |
| Wireframes, page layout and interaction design | `ux-design` | States the content and structure requirements |
| Scope, priorities and blocked dependencies | @{Orchestrator} | Flags them |
| Paid media | No skill covers it | Advises on content and audience pairing only |

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. A helper that reaches a checkpoint named in its kickoff stops there and hands back a checkpoint request: the task context, which checkpoint, a pointer to the plan or draft, and the question for @{SeniorAdviser}. It never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).

A strategy document, audit, calendar or style guide moving to `03 Deliverables/` passes the QA Gate (@{QAComplianceReviewer}) first ([QA Gate SOP](../../../Resources/SOPs/QA%20Gate%20SOP.md)). Full-pipeline content strategy work is tracked through delivery by the Orchestrator.
