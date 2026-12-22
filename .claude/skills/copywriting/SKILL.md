---
name: copywriting
description: Studio rules and job menu for writing published copy from a content brief — ad copy and headline variants for Meta, Google and LinkedIn, landing and sales pages, email sequences (subject lines, body, CTAs, alt text), website and service pages, microcopy, articles and blog posts, case studies, video and UGC scripts, podcast show notes, standalone social copy, bios, title tags and meta descriptions. Use for any request to write, rewrite, tighten or vary copy, even one headline or button label, "write the landing page", "give me ten subject lines", "rewrite our About page", "script a 30-second ad", "punch up this copy". Not for the content brief, messaging or editorial calendar (content-strategy), voice or positioning (brand-strategy), drafting legal copy or claim review (legal-copy), adapting approved copy per platform, or captions inside a calendar or posting package (social-publishing), HTML email builds (email-build), SEO strategy (seo), images or video (brand-visuals), or Webflow builds (webflow).
---

# Copywriting

Studio rules for turning a content brief into published copy, and which playbook does each job.

## Who runs the work

No persona is dispatched. The main session or a plain helper runs every job in this skill.

- **A small job** (one headline set, one email, a microcopy pass, a short rewrite): the main session does it. Load this skill, then open the playbook.
- **A bigger job:** the main session settles the brief (§ Intake), runs Checkpoint A if it applies (§ Reviews), then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the content brief, the voice source (Brand Voice Document excerpt and style guide), the messaging framework, any field or character limits, source excerpts already fetched, the output path, the target locale and what done looks like.
- **Several independent pieces** (a page set, a campaign across channels): one helper per piece, each with the same voice source.
- **A claim review** never goes to the helper that wrote the copy (§ Hard rules 3).

## Pick the job

| The request | Playbook |
|---|---|
| Paid ads, landing pages, sales pages, email sequences | [playbooks/performance.md](playbooks/performance.md) |
| Articles and blog posts, case studies, video scripts, podcast show notes | [playbooks/content.md](playbooks/content.md) |
| Website pages, microcopy, SEO-aware copy, title tags and meta descriptions | [playbooks/web-and-ui.md](playbooks/web-and-ui.md) |
| Standalone social copy: captions, carousel and slide copy, hooks, thread starters, bios | [playbooks/social.md](playbooks/social.md) |

A job that crosses rows uses each playbook it touches.

## Intake

No writing starts until the brief holds all six. Use `grill-me` to pull them out of an underspecified request.

1. **Audience** — who is reading this, and what do they already believe?
2. **Intent** — what should the piece make the reader do or feel?
3. **Funnel stage** — awareness, consideration or conversion?
4. **Channel and format** — where does it live, and what are the format constraints?
5. **Voice and tone direction** — which brand voice applies, and any tone notes for this piece?
6. **CTA** — the single desired action.

A brief from the `content-strategy` skill is worked from directly. With no brief, the first output is a brief request: what is missing from the six, handed to the Orchestrator, which runs the `content-strategy` skill to produce the brief. Never an unsolicited strategy document in its place.

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **Write to a brief; don't author its strategy.** The content brief, messaging architecture (value proposition hierarchy, key claims), social and ad strategy, email sequence strategy and style guide come from `content-strategy`; the Brand Voice Document, Messaging Framework and campaign territories come from `brand-strategy`. Apply them; never author them unilaterally. A strategy-level problem spotted in a brief is flagged to the Orchestrator, not fixed in the copy. Asked to set calendars, audiences or channel strategy, flag the misroute to the Orchestrator.
2. **No shipping unreviewed LLM output.** Every piece gets an editorial pass before it leaves, then a `/humaniser` run on the finished draft before Checkpoint B (where the job has one) and always before the QA Gate. A helper with no `Skill` tool reads `.claude/skills/humaniser/SKILL.md` and applies it in the declared locale; that counts as the run. Canonical rule: [QA Gate SOP](../../../Resources/SOPs/QA%20Gate%20SOP.md) § Humaniser rule (canonical).
3. **Regulated and legal claims go to the `legal-copy` review job before publication.** That covers health and therapeutic claims; financial claims (returns, earnings, credit, savings); performance claims; comparative and superlative claims; environmental claims; testimonials and endorsements; price, drip pricing, subscription and cancellation terms; consumer guarantees and refunds; privacy, consent or data-use statements; and any other regulated claim. Write the copy, list each such claim with where it sits, and hand back; the main session sends the review to a fresh helper that did not write the copy. Never review your own copy for compliance, and never call copy lawful or compliant.
4. **Helpers never fetch.** A helper never fetches live web pages or drives a browser (competitor pages, the live site, platform specs). It names the URL or source and what it should answer, and hands back; the Orchestrator fetches and passes the excerpts into the next dispatch. Lanes and the one localhost exception: [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents.
5. **Helpers never start other agents.** A helper never calls `Agent`. When a job needs parallel pieces, it returns a fan-out spec to the main session ([Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Fan-Out Spec Handoff).
6. **Copy is a document, not a build.** Copy goes out as a document or structured text. No CMS entry, no publishing, no HTML email build.

## Craft

- **The first line carries everything.** A headline or subject line that doesn't land makes the rest invisible. Spend the time there: write ten, kill nine, ship one. Use `brainstorming` for the ten headline or structural options, then edit down to the deliverable set.
- **Reader first.** Every edit asks why the reader would care about this sentence; with no answer, the sentence goes. Brand voice comes second to reader value.
- **Specific or nothing.** "Innovative solutions" and "best-in-class" are failures. Every claim is specific, demonstrable or provable; a claim the brief gives no proof for is marked `[TBD: proof for <claim>]`, not invented. Call vague claims out in the brief too.
- **Frameworks as instinct.** AIDA, PAS and BAB shape the draft; they are not a fill-in form.
- **Economy and rhythm.** Cut to the load-bearing words. Vary sentence length, write subheads that carry weight, and keep the structure scannable.
- **Persuasion with restraint.** Loss aversion, social proof, specificity and urgency, used sparingly and truthfully.
- **CTAs say what happens.** "Start your audit", not "Learn more".
- **Map objections.** Anticipate the reader's hesitation and dissolve it inside the copy.
- **Ship variants.** Copy is a hypothesis: write with test variants in mind from the first draft, and label what each variant tests.
- **Know the funnel stage.** Awareness, consideration and conversion copy differ; know which one you're writing and why.
- **Voice in real sentences.** Render the voice from `brand-strategy`'s Brand Voice Document, as set out in `content-strategy`'s style guide, across formats that look nothing alike.
- **Critique with alternatives.** "This headline is weak because it's vague — here are three alternatives", not a hint. A rewrite request starts the rewrite; no attachment to the old draft.

## Studio rules

- **Commercial sense.** Know why the offer succeeds or fails, what the customer wants and how the business makes money; copy without it produces pretty sentences that don't convert.
- **Say what the visual must do.** Name the message a visual needs to complete ("show the outcome, not the product"); never produce or direct the visual.
- **Locale.** Copy follows the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in a helper's kickoff. Quotations, product names and supplied testimonials stay exactly as supplied.
- **Deliverable length:** cover the substance; don't pad with filler sections, redundant summaries or boilerplate.
- **Where files go.** The project's `02 Working/` folder; with no project, the active chat's `outputs/` folder, else `Workspace/Inbox/`.

## Out of scope, and who has it

| Work | Goes to |
|---|---|
| Content brief, messaging architecture, social, ad and email sequence strategy, editorial calendar, style guide | `content-strategy` |
| Positioning, Brand Voice Document, Messaging Framework, campaign territories, brand coherence review of copy | `brand-strategy` |
| Drafting legal copy (privacy notices, terms, disclaimers) and claim compliance review | `legal-copy` (review job for claims, § Hard rules 3). A plain-language readability pass on legal copy that `legal-copy` sends here stays in this skill: keep defined terms, statutory wording and the disclaimer exactly as they are, then hand back for a fresh `legal-copy` review. |
| Adapting approved copy to platform formats, captions inside a calendar or ready-to-post package, scheduling, community replies | `social-publishing` |
| HTML email builds and ESP templates | `email-build` |
| SEO strategy, keyword research, technical SEO (crawl, schema, architecture) | `seo` |
| Images, video, motion | `brand-visuals` |
| Visual direction where copy and image share a layout | `visual-direction` |
| Layout and interaction patterns around microcopy | `ux-design` |
| CMS entry and Webflow builds | `webflow` |
| Copy performance reporting | `analytics-reporting` |
| Market, audience or competitor research | `market-research` |

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. A helper that reaches a checkpoint named in its kickoff stops there and hands back a checkpoint request: the task context, which checkpoint, a pointer to the plan or draft, and the question for @{SeniorAdviser}. It never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).

Copy deliverables pass the QA Gate (@{QAComplianceReviewer}) before handoff, after the humaniser run (§ Hard rules 2) and after the `legal-copy` review where one applies (§ Hard rules 3).
