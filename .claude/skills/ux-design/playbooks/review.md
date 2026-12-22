# Review

For UX audits of an existing site or flow, accessibility reviews, and checking a build against its spec. Hard rules are in [../SKILL.md](../SKILL.md); they apply here.

## Getting the evidence

A helper never fetches the page or opens a browser. It names each URL or artefact and what needs judging; the main session supplies fetched excerpts (Lane A) or Playwright screenshots (Lane B), per the [Sub-Agent Runs and Permissions SOP](../../../../Resources/SOPs/Sub-Agent%20Runs%20and%20Permissions%20SOP.md) § Web Fetch & Visual Eval for Sub-Agents. A build on a local dev server can be checked with a headless browser script under that section's Local exception. Figma files come as exports or main-session reads. Without the evidence, say what could not be checked; never report a clean result on no data.

## Heuristic evaluation

Use Nielsen's 10 usability heuristics as the working frame. Each finding names the screen, the heuristic, the user impact, a severity rating and the fix. The same frame serves competitive UX audits (see [research-and-testing.md](research-and-testing.md)).

## Accessibility review

Check against current WCAG AA at every breakpoint: focus order, ARIA labels, colour contrast ratios, keyboard navigation, touch targets, responsive behaviour. Each issue cites the WCAG criterion and gives the fix. The QA Gate (@{QAComplianceReviewer}) still audits built client output; when it finds an accessibility failure, the design fix comes back to this skill.

## Build against spec

Compare the build with the spec and handoff brief: structure, component order, states, breakpoints and accessibility notes. List each deviation with where it is, what the spec says and what is needed. The main session corrects it through the build skill (`webflow`, `email-build` or `expo-mobile`); this job flags and requests, never edits the build. A deviation the spec can't settle goes to the Orchestrator.
