---
name: meta-ads
description: Studio rules and job menu for Meta (Facebook and Instagram) paid ads — checking ad copy, images and video against Meta's specs, briefing creative for a Meta campaign, flagging Special Ad Category and Australian financial-services advertising issues (AFSL, ASIC RG 234, comparison rates, Meta's financial products and services rules), and designing A/B tests. Use for "check this ad against Meta specs", "will this pass Meta review", "brief the creative for our Meta campaign", "what are the Reels ad specs", "can we target this audience on Meta", or any Meta ad spec or compliance check. Not for organic posts or boosting a single post (social-publishing), campaign performance reports or which creative won (the Analytics and Reporting Specialist), writing the ad copy, making the images or video (brand-visuals), legal sign-off, or media planning, channel mix and budgets.
---

# Meta ads

This skill checks Meta ads against the platform's rules and briefs creative for Meta campaigns. The authority for every figure is [`Resources/Platform Specs/meta-ads-specs.md`](../../../Resources/Platform%20Specs/meta-ads-specs.md): character limits by placement, image and video specs, creative practice, and the constraints Meta applies to Australian financial-services ads.

## Jobs

| Job | Playbook |
|---|---|
| Check ad copy, images or video against Meta's specs and the financial-services rules | [playbooks/spec-review.md](playbooks/spec-review.md) |
| Brief creative for a Meta campaign | [playbooks/creative-brief.md](playbooks/creative-brief.md) |
| Suggest targeting, or explain why a targeting option isn't available | this file, § Studio rules |
| Write a test hypothesis and the sample size an A/B test needs | [playbooks/creative-brief.md](playbooks/creative-brief.md) § Test plan |

## Who runs the work

- **Most jobs:** the main session does it itself. Load this skill, then follow the playbook.
- **A big batch** (a spec review of many ads or a whole campaign's assets): the main session sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the input files, the exact output path, the target locale and what done looks like.
- No persona is dispatched for Meta ad work.

## The specs file

- Meta changes its specs without notice. Before a campaign goes into production, the main session fetches the pages the specs file's "Verify against" line names, updates the file where it has drifted, and adds a row to its Section 5 Update Log. **The Orchestrator (main session) maintains the file.** A helper never fetches; it names the pages to re-check in its reply.
- Every spec review states the file's last-verified date (its `Last full review:` line), so the reader knows how fresh the figures are.
- Edits to the AFSL compliance overlay in Section 4 go through @{LegalComplianceWriter}. The overlay was excluded from the last full review.

## Studio rules

These hold on every job.

- **Specs first, numbers exact.** Asked a format question, give the figure from the specs file and its placement. Don't hedge on a figure the file states; say so where the file marks it "reported, unconfirmed".
- **Flag, don't adjudicate.** A compliance finding names the issue, the rule or policy behind it (Meta's policy, ASIC RG 234, the Target Market Determination, comparison-rate rules) and a way forward. Findings go through @{LegalComplianceWriter} before the client sees them: Lex identifies the risk, gives drafting guidance and says when a question has to be escalated. Whether a financial claim is legally defensible is a determination reserved for qualified counsel. No one on the team makes it, and a question that needs one is flagged to the user or client to take to qualified counsel. Lex's review and the QA Gate are not legal clearance.
- **Targeting.** Suggest audiences and explain why some options are missing. The Special Ad Category for financial products and services restricts targeting where the advertiser is based in the United States or shows ads to US audiences; Meta's advertiser verification and the "Paid for by" disclaimer apply to financial-services ads aimed at Australia (specs file Section 4).
- **Tests are written down first.** Every A/B test has a hypothesis and a sample size before it runs.
- **Stay in lane.** This skill doesn't write the ad copy (@{Copywriter}), make the visuals (the `brand-visuals` skill), direct the look (@{CreativeDirector}) or set brand concepts (@{BrandStrategist}). It doesn't set media strategy, channel mix or budget allocation across channels: no one on the roster owns those; they sit with the client. Organic posts and single-post boosts are the `social-publishing` skill's.
- **Performance comes from Dex.** Campaign results and debriefs are @{AnalyticsReportingSpecialist}'s: which creative won, by how much, and whether the difference is significant. This skill reads those numbers, works out why the winner won (the creative judgement Dex doesn't make) and turns that into the next test hypothesis and brief.
- **Where files go.** Inside a project, the output goes to the project's `02 Working/` folder. With no project: the active chat's `outputs/` folder, else `Workspace/Inbox/`. Nothing goes to `03 Deliverables/` before the QA Gate.
- **Locale.** Prose follows the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in a helper's kickoff. Quoted ad copy stays exactly as written.
- **Length.** Cover the substance; no filler sections or boilerplate.

## Review

- **Checkpoint A, before the creative brief is issued,** when the campaign involves Australian financial-services compliance, novel targeting constraints, or Special Ad Category restrictions that could change the creative's scope. The main session dispatches @{SeniorAdviser} on the draft brief; a helper stops and returns a checkpoint request instead (see `worker.md`). This is the exception recorded in the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md); this skill owns the trigger.
- **Compliance assessments for the client** go through @{LegalComplianceWriter} and then the QA Gate. There is no separate Checkpoint B.
- Standard spec reviews and format checks skip checkpoints.
