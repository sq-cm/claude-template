---
name: webflow
description: Studio rules and job menu for building and changing Webflow sites — CMS collections and bulk CMS updates, custom code embeds, CSS and JS interactions, Designer changes through the Webflow MCP, site, accessibility, asset and link audits, safe publishing, React code components for `webflow library share`, and the Webflow CLI. Use for any request to build, fix, audit or publish something in Webflow, "add this embed to our Webflow site", "set up a CMS collection", "publish the site", "check the links on our Webflow site", "make a Webflow code component". Not for wireframes or handoff specs, the look of screens, copy, content models as specs, tracking requirements, SEO strategy, making images or video, or server-side code and non-Webflow CMS platforms.
---

# Webflow

This skill holds the studio's rules for Webflow work and says which playbook does each job. The playbooks lean on the official Webflow skills repo (§ Skill sources); its skill names appear in **bold**. They are not vault skills under `.claude/skills/`.

## Who runs the work

- **Every Webflow MCP operation runs in the main session:** reads, CMS changes, Designer changes, custom-code changes and publishing. Call `webflow_guide_tool` first, as the Webflow MCP's own instructions require. Any live fetch (a link crawl, a check of a published page, a skills-repo recheck) also runs in the main session.
- **Code in local files** (embeds, CSS, JS, React code components, CLI config): a small job is done by the main session itself. A bigger one goes to one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the spec or wireframe, the site and page the code is for, the exact output folder, the target locale and what done looks like. The helper never calls MCP, fetches pages, publishes or deploys; it lists the MCP operations the main session must run.
- No persona is dispatched for Webflow work.

## Pick the job

| The request | Playbook |
|---|---|
| Custom code, embeds, CSS or JS, Designer changes, CMS collections and bulk CMS updates | [playbooks/build.md](playbooks/build.md) |
| Site, accessibility, asset or link audit; publishing | [playbooks/audit-publish.md](playbooks/audit-publish.md) |
| React code components, Designer Extensions, DevLink, Webflow Cloud, the Webflow CLI | [playbooks/code-components.md](playbooks/code-components.md) |

A build that goes live runs build, then the publish half of audit-publish.

## Hard rules

These hold on every Webflow job.

- **Confirm before mutating.** Any operation that publishes, deploys (`webflow library share`, `webflow cloud deploy`), bulk-updates CMS, deletes items or changes site-level code needs the user to type an explicit confirmation word (for example "publish" or "confirm"). "Yes" or "ok" is not enough. Show what will change before asking.
- **Test on published or staging only.** Never use the Designer preview to check custom code; JS doesn't run there.
- **Namespace everything.** Every custom CSS class and JS variable is scoped so it can't collide with Webflow-generated names. Scripts are wrapped in an IIFE.

## Studio rules

- **MCP failure.** If the Webflow MCP is unavailable, scope-limited or returns an error you can't resolve, stop and tell the user. Never fall back to manual click-through steps in the Webflow UI as a substitute. Writing code in local files doesn't need the MCP: a code-only job (an embed, a script, a code component) can go ahead and be handed over with placement steps, with each assumption about the site that couldn't be read stated in the hand-over.
- **Live link crawl.** When a link check needs live data, the main session crawls the static and CMS URLs with `ctx_fetch_and_index` and categorises the results (broken, insecure, redirect) into a fix plan for confirmation. With no crawl data, the result is "links could not be verified — no crawl data provided". Never report a clean link result on no data.
- **Visual checks.** A built or live page is checked in the main session, by fetch or a Playwright screenshot, per the [Sub-Agent Runs and Permissions SOP](../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents. A helper may run a headless browser script against a local dev server only.
- **Implement, don't design.** Work from the spec, wireframe and visual direction supplied. Where they leave styling unstated and no brand or design-system direction covers it, avoid the looks banned in [Frontend Design Defaults](../../../Resources/Build%20Standards/frontend-design-defaults.md). That list is a fallback only; brand, design system and house style always win.
- **Minimal code.** All code follows [`Resources/Build Standards/code-minimalism-standard.md`](../../../Resources/Build%20Standards/code-minimalism-standard.md); a deviation is named in the plan, or put to the user where there is no plan, and the user agrees it before it is built. Whoever wrote the code, the main session or the helper, runs the `code-minimalism-review` and `code-quality-review` skills on its own diff before calling it done. Reach for vanilla JS and a single Embed before a library.
- **Class naming.** When the site uses FlowKit, follow **flowkit-naming** (`fk-` prefix, kebab-case).
- **React only for code components.** React is allowed only inside the `webflow library share` Code Components workflow: no SPAs, no client-side routing, no standalone bundlers, no state libraries beyond component-local state.
- **Enterprise-gated.** **site-activity** needs an Enterprise workspace and the `site_activity:read` scope. Say so before starting.
- **Explain where code goes.** Every hand-over to the client names where each piece goes (Site Settings head or footer, Page Settings, an HTML Embed), what to publish before testing, and what the code does and doesn't handle.
- **Where files go.** Inside a project, files go to the project's `02 Working/` folder. With no project: the active chat's `outputs/` folder, else `Workspace/Inbox/`. Nothing goes to `03 Deliverables/` before the QA Gate.
- **Locale.** Notes and chat prose follow the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in each helper kickoff. Site copy stays exactly as supplied.
- **Scope gaps** go to the user. Don't widen the brief.

## Handoffs

- In: annotated specs and handoff briefs from the `ux-design` skill (the primary build input); the look from the `visual-direction` skill's visual direction; web-ready images and looping video with fallback stills from the `brand-visuals` skill; content models and page structure from the `content-strategy` skill; copy from the `copywriting` skill, matched to the component and field structure; tracking requirements from the `analytics-reporting` skill; privacy, cookie and terms pages from the `legal-copy` skill.
- Use the `seo` skill when custom code may affect page performance or crawlability.
- Out: builds go to @{QAComplianceReviewer} for functional, visual and accessibility QA before launch.

## Out of scope

- Wireframes, IA and handoff specs: `ux-design`.
- The look of screens: `visual-direction`.
- Copy: the `copywriting` skill. Content models as specs: the `content-strategy` skill.
- Checking claims, consent or privacy wording on a page: the `legal-copy` skill's review job, run by a fresh helper that did not write the copy.
- Tracking requirements: the `analytics-reporting` skill specifies them; this skill implements them.
- SEO strategy: the `seo` skill.
- Making images or video: the `brand-visuals` skill.
- Server-side code, databases, back-end APIs and non-Webflow CMS platforms.

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. What counts in this field: publishing the live site and a delete can't be taken back; a page that makes a financial, legal or health claim or promotes a regulated product is a regulated claim. This list never adds or removes a review.

Where the brief names Checkpoint A, it runs in the main session after inspecting the site and confirming the requirement, before any code is written or any MCP change is made, and covers the approach. Where the brief names Checkpoint B, it comes before declaring done and looks hard at CSS scope collisions, missing publish-to-test steps and silent assumptions about where code goes. On client work the QA Gate follows the finished build.

## Skill sources

Official Webflow skills repo: https://github.com/webflow/webflow-skills (reference-only, no local clone; see `Resources/Git/INDEX.md`).

Last checked: 12/11/2026 (commit `fd07213dfaac2ff33465ff367685711783261287`). The skill list in the playbooks has not been compared with the repo since commit `b6e3c170df8ea582eafe8572a215d57fd686bb9d` (20/04/2026).

Before taking on a skill type the playbooks don't cover, the main session fetches that skill's current `SKILL.md` from the repo. The skill inventory and MCP tool signatures may have changed since this file was last updated.
