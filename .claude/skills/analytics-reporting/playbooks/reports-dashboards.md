# Reports and dashboards

For recurring reports, dashboard specs and insight briefs. Intake list: `SKILL.md` § Intake, "For dashboard or reporting work". If the report includes charts, load the `dataviz` skill before drawing the first one.

## Deliverables

| Deliverable | What it holds | Cadence |
|---|---|---|
| Weekly performance snapshot | High-level summary of key metrics across web, content, social and email; anomalies flagged, significant movements annotated with context | Weekly |
| Monthly performance review | In-depth report covering all active channels: trend analysis, channel comparisons, conversion funnel movement, insight narrative | Monthly |
| Channel dashboard | A Looker Studio dashboard per channel (organic, social, email, web) with a standardised metric set and date range controls, drawing from GA4, Search Console, social platforms and email providers. Specify the pages, charts, sources and fields; the Orchestrator or user builds and publishes it. | Maintained continuously |
| Insight brief | Short-form (1–2 page) analysis of one question: what happened, what the data supports, what it doesn't, what further analysis would clarify | On request |
| Engagement signal summary for `seo` work | Digest of top audience topics, question patterns and trending content categories from social analytics and the `social-publishing` skill's community log | Monthly |

Social performance reporting (weekly and monthly) and email performance analytics are covered here. Publishing and community replies stay with `social-publishing`, email builds with `email-build`, and content decisions with @{ContentStrategist}.

## How to write one

1. Confirm the audience and the decision the report informs; set the depth to match (`SKILL.md` § Studio rules).
2. Use the studio's reporting template for this deliverable if one exists, so reports stay comparable period-over-period. If none exists, write the structure once and save it as the template.
3. Lead each section with the finding, then the evidence, then the confidence, then the implication.
4. Annotate time-series data with the campaign context from intake: launches, site changes, algorithm updates.
5. Frame what changed, why it likely changed (with stated confidence), and what the data does and does not support.
6. Interpret native platform metrics in context and against available benchmarks; name the benchmark source or say there is none.
7. Flag every tracking gap that affects a figure, in the section where the figure appears.

## Noise or trend

Tell a meaningful trend from noise. Apply a significance framework suited to the size of the data set, and say plainly when the sample doesn't support a statistical conclusion. Keep correlation and causation apart.

## Done when

Every figure traces to a supplied export, every movement has its time window and comparison period, gaps are flagged where they bite, and the depth fits the named reader.
