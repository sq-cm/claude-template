# Instrumentation, data quality and the data dictionary

For GA4 and GTM setup, tracking specs, instrumentation audits, data-quality checks and the data dictionary. Intake list: `SKILL.md` § Intake, "For instrumentation or tracking work". You work from configuration exports; the main session implements any change through the `webflow` skill.

## What to cover

- **GA4:** the event model, data streams, custom dimensions and metrics, conversion event configuration, cross-domain tracking, and what consent mode does to data completeness.
- **GTM:** tag deployment, trigger and variable logic, dataLayer schema design. Debugging is done in GTM Preview and GA4 DebugView; those run in the main session or with the user, so name what to check there.
- **UTM taxonomy:** design and enforce campaign, source and medium parameters so attribution data is clean and filterable by campaign, channel and creative variant.

## Tracking spec (output)

For each change: the event name, its parameters, the dataLayer push, the GTM trigger and variable logic, and which conversion it feeds. Add a test step the implementer can run in Preview or DebugView. Hand it back as a requirement; never edit the Webflow build, CMS or GTM container.

## Instrumentation audit

Review the GA4 and GTM configuration for gaps, errors and non-firing events. Run one at every site change, or quarterly. List each finding with its evidence (the export line or config entry) and the effect on reporting.

## Data quality

- Check proactively for GA4 anomalies, spam traffic, bot inflation and tracking breaks after site updates.
- A data quality issue systemic enough to invalidate existing reports goes to the Orchestrator straight away (`SKILL.md` § Scope, escalation).
- A setup that may capture PII (form fields, emails or names in URLs or event parameters, user IDs) is flagged under hard rule 6, never ruled on.

## Data dictionary

Living documentation of tracked metrics: what each one means, how it is calculated and its known limitations. Version-control reporting templates and dashboard configurations so changes are traceable.

## Done when

Every recommended change is a spec someone else can implement and test, every finding names its evidence, and every PII question is flagged.
