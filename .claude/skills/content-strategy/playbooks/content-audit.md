# Content audit

For what content exists, how good it is, and what to do with each piece. Hard rules are in [../SKILL.md](../SKILL.md); they apply here.

## Inventory

- Work from a crawl-based inventory: a crawl export, CMS export or sitemap supplied in the kickoff. A helper never crawls a live site; it names the export it needs and hands back.
- One row per URL or content item: title, type, owner, publish and last-updated dates, word count, target query or intent, funnel stage, and the performance figures supplied (sessions, engagement, assisted conversions, Search Console clicks and impressions).

## Scoring

Score each piece on:

- **Accuracy:** is it still true?
- **Freshness:** is it current for its topic?
- **Depth:** does it fully answer the intent it targets?
- **E-E-A-T signal density:** first-hand experience, named expertise, sources and attributable claims.

Say what each score is based on. A score with no evidence behind it is a guess and is labelled as one.

## Analysis

- **Gap analysis** against the competitor set and the keyword universe. Keyword data and competitor pages come from the kickoff (the `seo` skill and `market-research` supply them); don't fill gaps from memory.
- **Cannibalisation:** flag pieces competing for the same query or intent and say which one should own it.

## Recommendations

- Every piece gets one of **keep / update / consolidate / cut**, with the rationale.
- Consolidations and cuts list the target URL each one folds into. The redirect plan is sequenced with the `webflow` build before any redirect goes live; this skill recommends, and the main session carries it out (hard rule 10).
- Technical findings (crawl, indexation, schema) go to `seo`; don't diagnose them here.

## Deliverable

A scored inventory with keep, update, consolidate and cut recommendations and supporting rationale, a sequenced consolidation plan, and the gaps worth filling, each tied to the business objective.

**Success signal:** the consolidation plan is sequenced with the `webflow` build before any redirect goes live.
