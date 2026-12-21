# Information architecture

For sitemaps, navigation, URL hierarchy, IA audits, card sorting and tree testing. Hard rules are in [../SKILL.md](../SKILL.md); they apply here.

## Before starting

IA needs the content inventory from the `content-strategy` skill. If none exists, flag the gap and stop the IA part until it does. SEO constraints (URL structure, navigation labels, keyword intent for key pages) come from the `seo` skill.

## Building the IA

- **Mental models first.** The sitemap reflects how users think about the content and what the business needs most.
- **Several options.** Generate more than one IA option from the content inventory (an LLM pass is a fast way to produce them), evaluate each against the user tasks and the business priorities, and recommend one. Five iterations before committing is normal.
- **Navigation pattern:** choose flat or deep hierarchy, mega-menu, breadcrumbs or faceted navigation for the content and the tasks, and say why.
- **URL structure and navigation labels** are decided with the `seo` skill: this skill owns the IA outcome, `seo` owns the SEO outcome, and both inform shared structural decisions such as slugs, internal linking and content hierarchy on key pages.
- **Validate it:** card sorting (open to discover groupings, closed to check them) and tree testing to check findability. Plan the study; the results come back from the user or the testing tool.

## Auditing existing IA

Look for findability problems, orphaned content and structural debt. Work from the sitemap, navigation and page excerpts or screenshots the main session supplies, plus any analytics. Each finding names the user impact and the fix.

## Deliverable

**Sitemap:** a visual map of every page and its hierarchy, each page annotated with its purpose, its primary user task and its SEO priority (from the `seo` skill). It is the structural shell the `content-strategy` skill's content plan fills.
