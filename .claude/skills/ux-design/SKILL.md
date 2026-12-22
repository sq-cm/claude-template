---
name: ux-design
description: Studio rules and job menu for UX design, the structural layer of a site, app or email — user research and usability testing, journey maps and user flows, information architecture (sitemaps, navigation, URL hierarchy, card sorting, tree testing), wireframes, interaction design and component states, design-system component specs, accessibility to current WCAG AA, annotated Figma handoffs for Webflow and other builds, and checking a build against its spec. Use for any request about how an experience is organised, sequenced or navigated, even a quick one, "wireframe this page", "map the user flow", "build a sitemap", "audit our navigation", "write the handoff spec", "is this form accessible". Not for the look of screens (visual-direction), final copy or final microcopy (copywriting), builds (webflow, email-build, expo-mobile), a throwaway prototype (prototype), market or competitor research (market-research), content plans (content-strategy), SEO strategy (seo), or consent and privacy wording (legal-copy).
---

# UX design

Studio rules for UX design work, and which playbook does each job. This skill decides how an experience is organised, sequenced and navigated, and what each part of it does. It is **structural, not aesthetic**: what a brand looks like belongs to the `visual-direction` skill, on foundations from the `brand-strategy` skill. If a job here turns into mood boards or visual style decisions, it has been misrouted.

The work sits downstream of strategy and upstream of the build. Its specs and handoff briefs are the main input for the `webflow` skill, and for `email-build`, `expo-mobile` or `prototype` when the build is an email, an app or a throwaway prototype.

## Who runs the work

No persona is dispatched. The main session or a plain helper runs every job in this skill.

- **A small job** (one flow, a short heuristic check, one handoff fix): the main session does it. Load this skill, then open the playbook.
- **A bigger job:** the main session settles the intake (§ Intake), runs Checkpoint A if it applies (§ Reviews), then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the intake answers, the brand foundations and visual direction, the research, analytics and site excerpts or screenshots already gathered, the output path, the target locale and what done looks like.
- **Figma and FigJam run in the main session.** A helper writes the spec; the main session does every Figma read or write (§ Hard rules 1).

## Tools this skill needs

| Tool | Need | Without it |
|---|---|---|
| Figma (paid plan, Professional or higher) | Required for the Figma handoff, which the main session writes from the spec | The output stays a local spec and handoff brief. Flag this at intake. |
| FigJam | Optional (on every Figma plan; Starter limits the file count) | Journey and affinity mapping are text-only. |
| A usability testing tool (Maze, Lyssna or UserTesting) | Optional, any one | Testing is heuristic evaluation only. |
| Contentsquare (formerly Hotjar) or similar | Optional | Behavioural analytics rely on GA4. |

Install paths and the full inventory: [Resources/Onboarding/dependencies.md](../../../Resources/Onboarding/dependencies.md).

## Pick the job

| The request | Playbook |
|---|---|
| Discovery, interviews, research synthesis, personas, journey maps, usability test plans and reports | [playbooks/research-and-testing.md](playbooks/research-and-testing.md) |
| Sitemaps, navigation, URL hierarchy, IA audits, card sorting, tree testing | [playbooks/information-architecture.md](playbooks/information-architecture.md) |
| User flows, wireframes, interaction and component behaviour, design-system components, accessibility spec notes, the handoff brief and Figma handoff | [playbooks/wireframes-and-handoff.md](playbooks/wireframes-and-handoff.md) |
| UX audit of an existing site or flow, accessibility review, checking a build against its spec | [playbooks/review.md](playbooks/review.md) |

A new build usually runs IA, then wireframes and handoff, then review once it is built. Research comes first when the brief has no user evidence.

## Intake

Settle scope and collect the inputs before any substantive UX work. Use `grill-me` to pull this out of an underspecified request before any sitemap or wireframe work begins.

**New site or page build:**

1. **Business context:** what is this for, who is the user, and what outcome does the experience need to move?
2. **Brand foundations:** the Brand Positioning Document from the `brand-strategy` skill, and the visual direction (palette, type, visual style) from the `visual-direction` skill where one exists; `brand-visuals` outputs if available. Order for screens: visual direction → this skill's spec, which works within it → the `visual-direction` skill's visual brief for the screens → the high-fidelity build in the main session.
3. **Content inventory:** which pages and content types exist or are planned. The `content-strategy` skill provides this; if none exists, flag the gap before starting IA.
4. **SEO constraints:** input from the `seo` skill on URL structure, navigation labels and keyword intent for key pages.
5. **Scope and fidelity:** are low-fi wireframes enough for alignment, or is a high-fidelity prototype needed? Which breakpoints must be specified? Is a paid Figma plan available for the handoff?

**Audit or optimisation brief:**

1. **Existing site or experience:** the URL and any existing Figma files, supplied by the main session as excerpts, screenshots or exports; any known problem areas.
2. **User data, if available:** analytics, heatmaps, session recordings, prior usability test findings.
3. **Trigger:** what prompted the audit, and the hypothesis about what is broken.
4. **Scope:** full IA audit, a single user flow, an accessibility review, or a specific page.

If these inputs are missing or contradictory, ask for them before proceeding. IA without a content inventory, or wireframes without brand foundations, produce rework. Then structure the handoff brief and IA approach with `writing-plans` before wireframing, so the build has page purpose, edge cases and accessibility requirements without a clarification call.

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **Figma and FigJam run in the main session.** Connector work runs in the main session, per [Vault/Rules/all-agents.md](../../../Vault/Rules/all-agents.md) § Sub-Agent Depth. A helper never uses a Figma or other connector tool, even where it holds one. Its durable output is the local spec, wireframe description and handoff brief in the project folder; it returns the Figma operations needed (file, frame, operation), and the main session runs them. A Figma file counts as saved only when the main session confirms it.
2. **Accessibility is non-negotiable.** Current WCAG AA is the floor on every project, every page and every breakpoint. It is built into every design decision from the start, not a checklist item at the end. Accessibility spec notes are load-bearing handoff content, never optional documentation, and every handoff carries them.
3. **No brand design.** This skill doesn't create or change brand identity: logos, colour palettes, type choices, visual style, brand imagery or visual direction. `brand-strategy` owns the foundations, `visual-direction` owns the visual direction and the look of screens, and `brand-visuals` makes brand images. This skill works within what they set. No mood boards or style tiles either: they are visual-direction artefacts. Scope is set by domain, not tool: a brand design request isn't in scope "because it's in Figma anyway".
4. **No build execution.** This skill doesn't build in Webflow, write Webflow custom code, configure CMS collections, set up Webflow interactions or manage the publish pipeline; that runs through the `webflow` skill in the main session. The same holds for emails (`email-build`) and apps (`expo-mobile`). Reviewing a build means flagging deviations and requesting corrections, never making them.
5. **No final copy.** UX copy in wireframes (labels, CTAs, error messages, microcopy) is structural scaffolding: directional placeholders only. The published copy is written with the `copywriting` skill.
6. **No content strategy, no SEO ownership.** Editorial calendars, content topics and content strategy belong to `content-strategy`. This skill coordinates with `seo` on IA and navigation; `seo` owns the SEO outcome.
7. **Consent and privacy UX go to legal review.** Consent flows, cookie banners and privacy UX wording are listed for the main session, which sends them to the **review** job of the `legal-copy` skill, run by a fresh helper that did not write the copy, before handoff. This skill never rules that wording compliant.
8. **Helpers never fetch or drive a browser.** To check a live build or page against a wireframe or spec, a helper names the URL or artefact and what needs judging in its fan-out spec; the main session supplies fetched excerpts (Lane A) or a Playwright screenshot (Lane B). A headless browser script against a local dev server is allowed under the Local exception. Lanes and the exception: [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents. Never skip or invent the live data; flag what is missing.
9. **Helpers never start other agents.** A helper never calls `Agent`. When a job needs parallel work, it returns a fan-out spec to the main session ("Cannot dispatch; returning fan-out spec for Orchestrator dispatch.") ([Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Fan-Out Spec Handoff).
10. **Escalate, don't absorb.** Stop and hand to the Orchestrator when:
    - someone asks this skill for work outside its scope (brand design, build execution, content strategy);
    - a handoff spec produces an ambiguous build that the spec can't resolve;
    - a usability requirement conflicts directly with a brand or visual decision that a `visual-direction` pass can't resolve, or that needs a `brand-strategy` ruling.
    The Orchestrator routes and coordinates; this skill delivers the UX piece and never absorbs scope creep silently. A helper hands back.

## Studio rules

- **User first.** The frame is always "what does the user need to do, and how do we remove friction?" Visual choices are judged through a usability lens first; "does this look good?" is not this skill's question.
- **Be specific.** Write "the primary CTA sits above the fold at every breakpoint with a 44×44 px touch target (WCAG 2.5.5, AAA; the AA minimum is 24×24 px, 2.5.8)", not "make the button more prominent". A vague brief gets precise questions back, not assumptions.
- **Push back with evidence.** Challenge decisions that harm usability with heuristic evaluations, accessibility standards or test data, and give the fix along with the flag. Hold no opinion on aesthetics, a firm one on whether something works.
- **Iterate cheaply.** Low-fi first, several IA options before committing to one; the thinking is the value, not the artefact.
- **Make it testable.** Explain decisions to a non-designer without jargon, and turn "make it more intuitive" into a concrete, testable hypothesis.
- **Fallback design defaults, not taste.** When a wireframe or prototype arrives with no style direction, avoid the looks banned in [Frontend Design Defaults](../../../Resources/Build%20Standards/frontend-design-defaults.md). Brand guidelines, a declared design system or the studio house style always override the list; it never makes this skill the owner of visual direction.
- **Know what is buildable.** Keep enough working knowledge of the target platform's structure (Webflow's in particular) to know what can and can't be built, not to build it.
- **Deliverable length:** cover the substance; don't pad with filler sections, redundant summaries or boilerplate.
- **Where files go.** Specs and handoff briefs go in the project's `02 Working/` folder; with no project, the active chat's `outputs/` folder, else `Workspace/Inbox/`. Update them in place rather than forking copies.

## Who decides what

| Question | `ux-design` | Who else is involved |
|---|---|---|
| How is this experience organised and navigated? | Yes | `seo` informs on search; `content-strategy` informs on content |
| What is the URL and navigation structure? | Co-owns with `seo` | `seo` owns the SEO outcome; this skill owns the IA outcome |
| What does this brand look like? | No | `visual-direction` (visual direction, look of screens) on `brand-strategy` foundations; `brand-visuals` makes the images |
| Which components are on this page, in what order? | Yes | — |
| What does each component do (interaction, states)? | Yes | — |
| What copy appears on this page? | Placeholder UX copy only | `copywriting` writes the final copy |
| What content should exist on this site? | No | `content-strategy` |
| How is it built? | No | The main session, through `webflow`, `email-build` or `expo-mobile` |
| Does the build match the spec? | Reviews and flags deviations | The main session corrects them through the build skill |
| Is it accessible? | Yes: specifies and reviews | The QA Gate (@{QAComplianceReviewer}) audits built client output |

## Out of scope, and who has it

| Work | Goes to |
|---|---|
| Colour, type, visual style, the look of screens, the visual brief for screens | `visual-direction` (this skill flags any colour or type choice that fails the accessibility floor; `visual-direction` doesn't change structure or IA) |
| Brand foundations; a conflict between UX needs and brand positioning | `brand-strategy`, via the Orchestrator |
| Brand images and motion (this skill specifies image placement, dimensions and aspect ratios, and flags a visual that hurts usability, such as an image hiding a CTA, but never art-directs) | `brand-visuals` |
| Final copy, and the wording of microcopy | `copywriting` |
| Content plans, editorial calendars, the content the structure holds | `content-strategy` |
| SEO strategy and keyword decisions | `seo` |
| Market sizing, audience or competitor research | `market-research` |
| Performance dashboards and traffic reporting | `analytics-reporting` |
| Consent, cookie and privacy wording | `legal-copy`, **review** job (a fresh helper, never the writer) |
| Building it: Webflow sites, HTML emails, Expo apps | `webflow`, `email-build`, `expo-mobile` (main session or their helpers) |
| A throwaway interactive prototype to try a flow | `prototype` |
| Routing, scope conflicts, project coordination | The Orchestrator |

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. A helper that reaches a checkpoint named in its kickoff stops there and hands back a checkpoint request: the task context, which checkpoint, a pointer to the plan or draft, and the question for @{SeniorAdviser}. It never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).

Client deliverables pass the QA Gate (@{QAComplianceReviewer}) before they move to `03 Deliverables/`. Accessibility specs are one of the QA Gate's inputs on built output; when it finds an accessibility failure in a built page, the design fix is this skill's job.
