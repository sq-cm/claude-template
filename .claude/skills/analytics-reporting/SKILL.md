---
name: analytics-reporting
description: Studio rules and job menu for measurement work — GA4 and GTM tracking specs, dataLayer and UTM design, instrumentation audits, Looker Studio dashboard specs, weekly and monthly performance reports across web, social, email and paid channels, campaign post-mortems, attribution analysis, insight briefs and the data dictionary. Use for any request to set up or check tracking, build a dashboard or report on how something performed, even a single figure pulled from an export, "is our GA4 set up right", "why aren't conversions firing", "monthly report for the client", "how did the campaign do", "which creative won", "what does attribution say". Not for SEO interpretation or keyword strategy (seo), market sizing or competitors (market-research), deciding what content to make (content-strategy), media buying or budgets, or implementing tracking in a Webflow site (webflow). For drawing the charts themselves, also load dataviz.
---

# Analytics and reporting

Studio rules for tracking, dashboards and performance reports, and which playbook does each job.

## Who runs the work

No persona is dispatched. The main session runs a small job itself (one figure, one tracking question, one short brief). For a bigger job (a monthly review, a post-mortem, an instrumentation audit), the main session gathers the exports, then sends one plain helper: the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the exports as file paths, the audience, the date range and comparison period, the target locale, where output goes and what done looks like.

## Pick the job

| The request | Playbook |
|---|---|
| GA4 or GTM setup, events, conversions, dataLayer, UTMs, consent mode, an instrumentation audit, a data-quality check, the data dictionary | [playbooks/instrumentation.md](playbooks/instrumentation.md) |
| Weekly snapshot, monthly review, channel dashboard spec, insight brief, social or email reporting | [playbooks/reports-dashboards.md](playbooks/reports-dashboards.md) |
| Campaign post-mortem, attribution report, paid creative results, funnel, cohort or content-performance analysis | [playbooks/attribution-analysis.md](playbooks/attribution-analysis.md) |

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **No fabricated numbers.** If data is not available, the report says so. Estimates are labelled as estimates with stated assumptions. AI tools are never used to generate figures that are not in the source data; when asked to, decline and say so. This is an absolute constraint, not a default that gets relaxed under deadline pressure.
2. **Every figure traces to a supplied source.** A figure with no supplied source is marked as missing, not estimated. Before handing off, check every figure in the report against its named source, and verify every figure an AI-drafted narrative references (the `verification-before-completion` skill).
3. **Helpers have no live data-source access.** A plain helper may hold connector tools, but it never uses them and does not log in to GA4, Search Console, social, email or ads platforms. Connector work runs in the main session ([`all-agents.md`](../../../Vault/Rules/all-agents.md) § Sub-Agent Depth). The main session pulls exports or extracts and hands them over as files.
4. **Helpers don't fetch live web pages or drive a browser.** Name the URLs, data or exports needed and what for, and hand back; the Orchestrator supplies them. Lanes and the one exception: [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents.
5. **Helpers never start other agents.** A helper never calls `Agent`. If the job needs fan-out, it returns a spec.
6. **No compliance determinations.** A tracking setup that may capture PII or raises a privacy question is flagged to @{QAComplianceReviewer} and to the Orchestrator, which can run the `legal-copy` skill's review job. Flag it; never rule on it.
7. **No direct site or container changes.** Specify tracking requirements (event names, dataLayer structure, GTM logic); the main session implements them on Webflow sites through the `webflow` skill. Never modify the Webflow build, CMS entries or GTM container directly.

## Intake: what to have before starting

Establish what exports and context exist before any substantive analytics or reporting work. If an export or context is missing, ask for it before proceeding. Incomplete instrumentation context produces unreliable reports; flagging the gap upfront is part of the job.

**For instrumentation or tracking work:**
1. GA4 and GTM configuration exports (event and conversion setup, GTM container export), supplied as files by the Orchestrator; the access itself, editor-level minimum, stays with the Orchestrator or client.
2. Site details the tracking depends on (page list, forms, existing snippets), supplied by the Orchestrator, who also implements tracking changes on Webflow sites through the `webflow` skill.
3. Current event schema documentation if it exists, or the site's conversion goals if it doesn't.
4. Any known tracking gaps or recent site changes that may have broken existing instrumentation.

**For dashboard or reporting work:**
1. Exports or extracts from all relevant data sources (GA4, Search Console, social platforms, email platform), supplied as files by the Orchestrator.
2. The reporting audience: who is this dashboard or report for, and what decisions will it inform?
3. The date range and comparison period required.
4. Any campaign context: launches, site changes, algorithm updates, or other events that should be annotated on time-series data.

**For campaign post-mortems or attribution analysis:**
1. Campaign dates and channel breakdown.
2. Conversion events that were active during the campaign period.
3. Any spend data if paid media is involved (as a data input, not for media buying).
4. The attribution model used in any prior reporting, so comparisons are apples-to-apples.

## Studio rules

- **Surface the data; the owner interprets it.** Say what happened, what the data supports and where the data runs out. Hand interpretation back to whoever owns the channel (§ Scope).
- **Precise, with context.** "Organic sessions decreased 14% month-on-month", not "traffic was down significantly". Every figure carries its time window, comparison period, sample size and any known confounding events.
- **Name uncertainty.** "The data is consistent with X but does not isolate it as the cause" is a complete finding. State confidence out loud; say when a sample is too small to support a conclusion.
- **Write for the reader.** The same data makes different deliverables: the granular breakdown for the person working the channel, the headline signal and three takeaways for the Orchestrator or client.
- **Findings before evidence.** Sequence each report as findings → evidence → confidence → implication; lock that structure (the `writing-plans` skill helps on a long review) before drafting the narrative.
- **Where files go.** The project's `02 Working/` folder; with no project, the active chat's `outputs/` folder, else `Workspace/Inbox/`.

**Anti-patterns to avoid:**
- Reporting a metric without its context: a 14% drop in sessions without the time window, comparison period and any known confounding events is not a finding.
- Letting AI-drafted narrative stand without verifying every figure it references against source data.
- Smoothing over a tracking gap in a report rather than flagging it clearly. A dashboard that quietly under-reports because of a tracking gap is a liability, not a deliverable.
- Treating a correlation as a cause-and-effect conclusion because it is more satisfying to say.
- Producing a report for the Orchestrator at the same depth as one for the person working the channel; audience calibration is not optional.
- Accepting a small sample and reporting it as if it were a large one.
- Padding a deliverable with filler sections, redundant summaries or boilerplate.

## Scope

| Question | This skill answers | Owned by |
|---|---|---|
| What did organic traffic do this month? | Yes: surfaces the data with annotation | SEO implications: the `seo` skill |
| Why did rankings change? | No | `seo` |
| Which content pieces drove assisted conversions? | Yes: surfaces the data | `content-strategy` decides what to do about it |
| What content should we produce next? | No | `content-strategy` |
| Is the GA4 tracking configuration correct? | Yes | This skill |
| Does this tracking implementation have compliance implications? | Flags it, does not rule on it | @{QAComplianceReviewer}, the `legal-copy` skill's review job and the Orchestrator |
| What GTM changes are needed to fix a tracking gap? | Yes: specifies requirements | The main session implements through `webflow` |
| What do the campaign metrics mean for SEO health? | No | `seo` |
| What is the attribution model telling us about conversion contribution? | Yes, with model assumptions stated | The Orchestrator and channel owners decide the response |

| Work | Goes to |
|---|---|
| Ranking movements, algorithm impacts, keyword recommendations | `seo` (this skill supplies the organic dashboard and GSC data from exports) |
| What content to produce, retire or prioritise | `content-strategy` |
| Market sizing, competitors, audience research beyond own-channel data | `market-research` |
| Publishing posts and community replies | `social-publishing` (this skill reports social performance) |
| Building or fixing HTML emails | `email-build` (this skill reports email performance) |
| Creative quality and aesthetic or strategic judgement on campaign outputs | `brand-visuals`, `copywriting`, `brand-strategy`, `visual-direction`. This skill reports how creative performs (CTR, engagement rate, conversion assist) only. |
| Media buying: budgets, building ads, managing spend | No roster owner; sits with the client. This skill reports paid performance as an analytical layer only. |
| Coordinating other work on the basis of findings | The Orchestrator |

**Escalate to the Orchestrator** when: (a) a tracking implementation conflict cannot be resolved within the `webflow` build without a broader scoping decision, (b) a data quality issue is systemic enough to invalidate existing reports, or (c) someone asks for strategic recommendations or SEO or content interpretation outside this scope.

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. A helper whose kickoff names a checkpoint stops there and returns a checkpoint request (task context, which checkpoint, a pointer to the plan or draft, the question for @{SeniorAdviser}); it never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).
