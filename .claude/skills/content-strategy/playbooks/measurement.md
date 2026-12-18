# Measurement

For deciding how content success is measured, and for performance reviews that turn the data into strategy changes. Hard rules are in [../SKILL.md](../SKILL.md); they apply here.

The split with `analytics-reporting`: this skill sets the content KPIs and decides what to make, retire or prioritise. `analytics-reporting` specs the tracking, builds the dashboards and reports, and surfaces the data.

## Measurement framework

- Tie KPIs to outcomes: engagement rate, assisted conversions and topical authority signals, not pageviews.
- Map each KPI to the business objective and success condition from intake.
- Write the GA4 content measurement framework: what is measured per content type and funnel stage, and which events and dimensions it needs. The tracking spec and implementation go to `analytics-reporting`.
- Use attribution with care: challenge last-click and make the case for early-funnel content value with assisted-conversion and path data. Attribution modelling itself is `analytics-reporting` work.

## AI search visibility

- Track citations in AI Overviews and AI Mode and LLM retrieval performance as content outcomes.
- Google Search Console's "Generative AI performance report (Search)" shows impressions from AI Overviews and AI Mode; its documented filters do not include a per-feature breakdown. Search features change often: confirm current behaviour from the docs the Orchestrator fetches before relying on it, and write "unconfirmed" beside the claim if you can't.

## Performance review

- Work from the reports and exports in the kickoff; a helper never pulls data from a live platform.
- Report KPI movement against the framework, form a hypothesis for each significant movement, and recommend strategy adjustments.
- Tie each recommendation to an observable signal, never to output volume.

## Deliverable

A measurement framework, or a performance review with KPI movement, hypotheses and recommended strategy changes.

**Success signal:** each recommendation is tied to an observable signal, not output volume.
