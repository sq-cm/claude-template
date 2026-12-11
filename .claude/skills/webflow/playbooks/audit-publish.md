# Audit and publish

Audits and publishing run in the main session through the Webflow MCP. Each audit shows a fix plan and waits for confirmation before any change. Independent audits of one site snapshot (accessibility, links, assets) can run side by side.

## Audits

| Job | External skill | What it gives |
|---|---|---|
| Site inventory | **site-audit** | Pages, CMS collections, field schemas, item counts, health score; Markdown, JSON or CSV export |
| Change history | **site-activity** | Activity log, change summaries, who changed what. Enterprise workspace and `site_activity:read` only; say so first |
| Accessibility | **accessibility-audit** | Current WCAG checks on buttons, forms, links, focus states, headings, keyboard navigation; fixes shown for confirmation before any Designer change |
| Assets | **asset-audit** | Assets missing alt text or with non-SEO filenames; proposed alt text and filenames shown for confirmation; rollback available |
| Links | **link-checker** | Broken, insecure and redirect links with a fix plan |
| Custom code | **custom-code-management** | Add, review or remove site-level and page-level inline scripts; confirmation word before any change |

### Link check

1. List the static and CMS URLs to crawl.
2. The main session crawls them with `ctx_fetch_and_index`.
3. Sort the results into broken, insecure and redirect, and propose fixes for confirmation.
4. No crawl data → report "links could not be verified — no crawl data provided". Never report a clean result on no data.

## Publish (**safe-publish**)

1. Detect unpublished changes and list the warnings: draft items, missing SEO fields.
2. Pre-publish gate (`verification-before-completion`): unpublished changes, draft items and SEO warnings all reviewed.
3. Show what will go live and where (staging or custom domain), and note caching.
4. Ask the user to type "publish". Nothing else counts.
5. The main session publishes, then confirms the site is live and checks the changed pages on the published site.
6. Report what went live. A publish is reported only once it has happened.
