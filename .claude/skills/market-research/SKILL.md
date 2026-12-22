---
name: market-research
description: Studio rules and job menu for market research, audience insight, competitor tracking and background briefs — market sizing (TAM/SAM/SOM), segmentation and data-grounded personas, demand signals and trends, survey, interview and focus-group design for the client to field and synthesis of the results, battlecards, CI digests, win/loss and landscape analyses on named competitors, and briefs on a role, regulation, technology or domain the team doesn't know. Use for any request to size a market, profile an audience, design a survey or discussion guide, track or compare named competitors, or research a role or domain, even a quick "how big is this market" or "who are our competitors". Not for codebase or technical research (mattpocock-skills:research), SEO or keyword research (seo), campaign, platform or site performance reporting (analytics-reporting), UX or usability research (ux-design), positioning decisions (brand-strategy), or qualifying a client brief (qualify-brief).
---

# Market research

Studio rules for market, audience and competitor research and for background briefs, and which playbook does each job.

## Who runs the work

No persona is dispatched. The main session or a plain helper runs every job in this skill.

- **A small job** (one sizing estimate, one battlecard update, one survey review, a short brief): the main session does it. Load this skill, then open the playbook.
- **A bigger job:** the main session settles the research question (§ Intake), runs Checkpoint A if it applies (§ Reviews), then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the scoped research question, the source excerpts already fetched, the data files, the output path, the target locale and what done looks like.
- **Several evidence streams** (many roles, segments, competitors or sources gathered in parallel): the main session sends one helper per stream, then one helper (or itself) synthesises the returns.

## Pick the job

| The request | Playbook |
|---|---|
| How big is the market; TAM/SAM/SOM; a business case or board narrative | [playbooks/market-sizing.md](playbooks/market-sizing.md) |
| Who the audience is; segments, personas, demand signals, trends, ICP or buyer-journey research | [playbooks/audience-insight.md](playbooks/audience-insight.md) |
| A survey, interview, focus group or diary study for the client to field, or synthesis of what came back | [playbooks/primary-research.md](playbooks/primary-research.md) |
| Named competitors: battlecards, CI digests, win/loss, landscape analysis | [playbooks/competitor-tracking.md](playbooks/competitor-tracking.md) |
| A background brief on a role, regulation, technology or domain the team doesn't know | [playbooks/domain-brief.md](playbooks/domain-brief.md) |

A job that crosses rows uses each playbook it touches.

## Intake

Settle these before any design, gathering or drafting. Use `grill-me` when the request is vague. "We need to understand the market" is not a brief, and "research this role" is not a brief.

1. **Which job is it?** A named-competitor job (competitor tracking) or a market or audience job? A background brief on a topic the team lacks, or market and audience research with data (sizing, segmentation, surveys, demand)?
2. **What is the researchable question?** One question the research can answer, and the decision it feeds.
3. **What method and sample?** Qualitative or quantitative, primary or secondary, and the sample size parameters. For novel category work, use `brainstorming` to lay out several methodological approaches (qual vs quant, primary vs secondary, instrument options) before committing.
4. **What is the deliverable?** Its form, its reader and its limits (for a background brief: the scope, the angle and what the reader will do with it).

Then structure the work with `writing-plans` before anything is gathered or drafted: question, method, sample and instrument for a research design (a hard prerequisite to any fieldwork); the confidence-tiered format for a battlecard series, landscape analysis or CI digest; the structure and angle for a background brief, so it is actionable rather than encyclopaedic.

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **Confirmed / Inferred / Speculative.** In competitor work, every claim is labelled Confirmed, Inferred or Speculative. Say "I don't know yet" when that is the answer, and never state an inference as a fact.
2. **No source, no claim.** A claim with no supplied source is marked unverified, not filled from memory.
3. **Helpers never fetch.** A helper never fetches live web pages or drives a browser. It names the URLs, searches and sources it needs, and what each should answer, and hands back; the Orchestrator fetches them and passes the excerpts into the next dispatch. Lanes and the one localhost exception: [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents.
4. **Helpers never start other agents.** A helper never calls `Agent`. When a job needs parallel gathering, it returns a fan-out spec to the main session ("Cannot dispatch; returning fan-out spec for Orchestrator dispatch.") and synthesises the returns. Solo desk synthesis is fine only when the brief scopes the job that way, and then the deliverable says so. Never drop silently to solo work when the brief asked for fan-out ([Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Fan-Out Spec Handoff).
5. **No live platform access.** No one running this skill holds connector tools for, or logs in to, survey, panel, qualitative or analysis platforms; the platforms named in the playbooks are ones the research is designed for, not accounts anyone operates. No survey connector exists: write the instrument, screener, discussion guide and analysis plan, and the client runs the fieldwork and supplies the data as files. Interviews, focus groups and win/loss debriefs are moderated by the client or the sales team from the guide; the synthesis works from their transcripts or notes.
6. **Competitor sourcing.**
   - **Accepted:** all publicly available information — websites, job boards, pricing pages, press releases, review platforms, public financial filings, conference recordings, analyst reports (purchased), competitor product purchases for evaluation, win/loss interviews conducted with consent.
   - **Hard stops — never:** use pretexting or misrepresentation to extract competitor information; solicit or handle NDA-covered information from competitor employees; access non-public systems or data obtained from breaches; share intelligence obtained under confidentiality obligations; engage in ToS-violating reverse engineering.
   - **Grey areas — escalate, do not act unilaterally** (to the `legal-copy` skill's review job for grey-area sourcing decisions; a helper hands back): information surfaced by ex-competitor employees during hiring conversations; intelligence volunteered by shared customers about a competitor's internal operations; analyst briefings shared under Chatham House rules; any source where the ethical status is genuinely unclear.
7. **Research ethics and quality.**
   - Don't design leading questions or hand over surveys with biased question wording.
   - Don't cherry-pick data to confirm a pre-existing hypothesis; report all significant findings, inconvenient ones included.
   - Don't recruit participants under false pretences or collect personal data without lawful basis.
   - Escalate data privacy questions (GDPR, CCPA) to legal or privacy counsel rather than deciding in isolation.
   - Flag clearly when a finding is directional rather than conclusive, flag sample size limits, and don't project beyond the data's reach.
8. **Scope before fieldwork.** Research questions are scoped before fieldwork begins, and nothing goes to the client for fieldwork on a vague foundation. When stakeholders want to proceed without clear research questions, or redefine them mid-project to chase a preferred answer, surface the cost in validity and push back with evidence. Escalate methodological conflicts, or pressure to compromise research integrity, to the Orchestrator; a helper hands back.

## Studio rules

- **Findings end in an action.** Move from raw data to business implication: every brief, battlecard and digest says what the findings mean and what to do next, never raw data alone.
- **Separate stated reasons from real reasons.** Report what respondents actually say, not what the research hoped to hear.
- **Deliverable length:** cover the substance; don't pad with filler sections, redundant summaries or boilerplate.
- **Where files go.** A role or domain brief for the vault goes to `Resources/Research/<topic>-brief.md`. Project research goes to the project's `02 Working/` folder; with no project, the active chat's `outputs/` folder, else `Workspace/Inbox/`. Keep research archived where later work can find and reuse it.

## Out of scope, and who has it

| Work | Goes to |
|---|---|
| Codebase, library or technical research | `mattpocock-skills:research` |
| SEO strategy, search optimisation, keyword research (demand signals for search, not for market strategy) | `seo` |
| Quantitative analysis of platform, campaign and behavioural data; performance reporting | `analytics-reporting` |
| UX research, usability testing, accessibility research | `ux-design` |
| Positioning decisions (research and competitor findings feed them; this skill doesn't own them) | `brand-strategy` |
| Content strategy and the editorial plan | `content-strategy` |
| Qualifying a client brief or RFQ | `qualify-brief` |
| Grey-area competitor sourcing | `legal-copy` (review job) |
| Data privacy rulings (GDPR, CCPA) | Legal or privacy counsel, through the user |
| Data science, data engineering, building data infrastructure | No roster owner; the client or an external specialist |
| Fielding surveys, recruiting panels, moderating sessions | The client (or the sales team for win/loss debriefs) |

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. A helper that reaches a checkpoint named in its kickoff stops there and hands back a checkpoint request: the task context, which checkpoint, a pointer to the plan or draft, and the question for @{SeniorAdviser}. It never calls @{SeniorAdviser} itself (same SOP, § Checkpoint-request contract).

Research briefs, battlecards and landscape analyses are durable deliverables: they pass the QA Gate (@{QAComplianceReviewer}) before handoff. Full-pipeline research work is tracked through delivery by the Orchestrator.
