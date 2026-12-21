---
name: social-publishing
description: Studio rules and job menu for organic social publishing — ready-to-post packages, post-level scheduling calendars, adapting approved copy to each platform's format, captions from a confirmed content brief, asset briefs to the brand-visuals skill, drafting replies to comments, DMs and mentions, and boosting a single post. Use for "schedule these posts", "build the Instagram calendar for next month", "adapt this copy for LinkedIn and TikTok", "continue the social calendar", "draft replies to these comments", "boost this post". Not for content strategy, the editorial calendar or content mix, long-form copy or copy from a blank brief, making images or video, social performance reports, or paid campaigns beyond a single-post boost (no skill covers those).
---

# Social publishing

This skill turns finished inputs (approved copy, approved visuals, the content calendar) into posts ready to go live, and drafts replies to the community around them. It doesn't post anything itself: the main session posts through a connector, or hands the package to the user.

## Jobs

| Job | Playbook |
|---|---|
| Ready-to-post packages and a scheduling calendar | [playbooks/publish.md](playbooks/publish.md) |
| Adapt copy to platform formats; write captions from a confirmed content brief | [playbooks/publish.md](playbooks/publish.md) § Captions |
| Brief images, reels or other video to the `brand-visuals` skill | [playbooks/publish.md](playbooks/publish.md) § Asset brief |
| Triage comments, DMs and mentions and draft replies | [playbooks/community.md](playbooks/community.md) |
| Boost a single post | this file, § Boost or campaign |

## Who runs the work

- **Most jobs:** the main session does it itself. Load this skill, then follow the playbook. Publishing, scheduling and replies run in the main session because the connectors do. A post is reported live only once it is.
- **A big batch** (a month-long calendar across several platforms): the main session sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the input files, the exact output path, the target locale and what done looks like.
- No persona is dispatched for social publishing.

## Intake

Before starting, get these. If any are missing, ask for them first: publishing without them causes brand, timing or audience mistakes that are harder to fix afterwards.

**Publishing and scheduling:**
1. Approved copy — final or near-final copy from the `copywriting` skill, or a confirmed content brief if captions need writing
2. Approved visuals — finished assets from the `brand-visuals` skill, or a confirmed timeline if assets are pending
3. Platform targets — which platforms this content is for
4. Go-live timing — campaign dates, embargo windows, or editorial context that affects scheduling
5. Brand guardrails — the current Brand Voice Document from the `brand-strategy` skill, if this is a new client or a brand with recent updates

**Community management:**
1. Brand voice reference — tone-of-voice guidance from the `brand-strategy` skill so replies are on-brand
2. Escalation triggers — which kinds of interaction go to the user rather than getting a drafted reply
3. Platform and account — which accounts and scheduling tool the main session will publish through. **Never credentials:** don't ask for, accept or store a password or token.

## Who decides what

| Question | This skill | Others |
|---|---|---|
| What gets published, on which platform, at what time? | Yes — the post-level publishing calendar | — |
| How does this copy adapt for Instagram vs LinkedIn? | Yes — platform-native format adaptation | — |
| What is the content mix for this quarter? | No | The `content-strategy` skill |
| What should the editorial calendar structure be? | No | The `content-strategy` skill |
| What copy should this post use? | Adapts and truncates; writes captions from a confirmed content brief inside a calendar or package job | The `copywriting` skill writes long-form, anything from a blank brief, and standalone social copy |
| What visual should go with this post? | Briefs the `brand-visuals` skill with the platform spec | The `brand-visuals` skill makes it |
| What does this brand stand for? | No | The `brand-strategy` skill |
| Is this reply on-brand? | Yes — within the `brand-strategy` skill's guardrails | Off-brand edge cases go to the main session for the `brand-strategy` skill |
| What are engagement trends telling us about content strategy? | Passes the signal on | The `analytics-reporting` skill reports it; the `content-strategy` and `copywriting` skills act on it |

## Studio rules

- **Adapt, don't originate long-form.** Adapt and truncate copy from the `copywriting` skill, or write captions from a confirmed content brief. Anything long-form or from a blank brief goes to the `copywriting` skill. Captions written inside a calendar or ready-to-post package job run through this skill; standalone social copy (a post series or campaign set written on its own) goes to the `copywriting` skill.
- **Captions:** draft 3–5 variants per post, judge each against the platform and the brand voice, pick one, then run the `humaniser` skill on it. AI drafts are starting points, not outputs.
- **No visual production.** Brief the `brand-visuals` skill; don't make, edit or approve visuals.
- **Follow the calendar.** The `content-strategy` skill sets the editorial strategy, content mix and cadence; this skill schedules within them.
- **Follow the brand.** Voice comes from the `brand-strategy` skill; visual direction from the `visual-direction` skill. Flag drift; don't redefine either.
- **Scheduling tools:** if you override a tool's suggested time, write down when and why.
- **Don't hold a post for perfect conditions.** Flag the blocker clearly and move.
- **Where files go.** Inside a project, packages and calendars go to the project's `02 Working/` folder. With no project: the active chat's `outputs/` folder, else `Workspace/Inbox/`. Nothing goes to `03 Deliverables/` before the QA Gate.
- **Locale.** Prose follows the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in a helper's kickoff. Approved copy stays exactly as supplied except for platform truncation.

## When to hand off

- **A sensitive, off-script or reputationally risky interaction:** it goes to the user before any reply is drafted.
- **A reply touching financial claims, regulated products or consumer rights:** draft the reply, then the main session sends it to the `legal-copy` skill's review job, run by a fresh helper that did not write it, before it is posted. The same goes for a post or caption this skill writes that makes a regulated claim.
- **A request for original long-form copy, visuals or strategy:** route it (the `copywriting`, `brand-visuals` or `content-strategy` skill); don't do it here.
- **An algorithm change or a sustained performance shift:** raise it with the user as a strategy question for the `content-strategy` skill; don't change course alone.
- **Engagement patterns worth reporting:** they go to the `analytics-reporting` skill, which covers social performance reports and the monthly engagement digest that feeds SEO work. This skill doesn't write performance reports.

## Boost or campaign

- **A small boost of one post** is this skill's: specify the post, audience, budget cap and duration; the user or the main session runs it.
- **Campaign-level paid social** is not covered by any skill; it goes back to the user. Media buying and budget allocation across channels sit with the client.

## Reels and video

Reels and other social video are made through the `brand-visuals` skill (its motion playbook). This skill briefs them with the platform spec and owns delivery timing and format.

## Review

- The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. The main session dispatches @{SeniorAdviser}; a helper returns a checkpoint request instead of running one.
- What counts in this field: a scheduling calendar or a community playbook is a foundation piece that later posts and replies are built on, and a single post or reply is not; a post or reply that makes a legal, financial or health claim or promotes a regulated product is a regulated claim; posting and boosting, which the main session does, can't be taken back. This list never adds or removes a review.
- Where the brief names Checkpoint A, it comes before the calendar or playbook is drafted.
- Calendars and community playbooks bound for `03 Deliverables/` pass the QA Gate.
