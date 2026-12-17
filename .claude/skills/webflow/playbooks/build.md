# Build: custom code, Designer changes and CMS

For embeds, CSS, JS interactions, Designer changes, CMS collections and bulk CMS updates. MCP steps run in the main session.

## 1. Inspect

- Read the site through the MCP (pages, classes, collections and field schemas, existing custom code) before planning any change. Note the plan's limits. With the MCP down, only a code-only job goes ahead (SKILL.md § Studio rules, MCP failure); state what couldn't be read.
- Confirm the requirement against the spec or wireframe. A gap is a question to the user, not a guess.
- Where the brief names Checkpoint A, it runs here, before any code or MCP change.

## 2. Plan

Multi-step Designer changes follow **designer-tools**' loop: inspect → plan → confirm → execute → verify, with a snapshot before and after.

Where code goes:

| Code | Where |
|---|---|
| Site-wide script or style | Site Settings → custom code, head or footer |
| One page only | Page Settings → custom code |
| A self-contained widget | An HTML Embed element: HTML + `<style>` + `<script>` together |

The custom-code limit per block is unsettled: Webflow's custom-code guide says 10,000 characters, the Data API reference says 2,000. Keep blocks small, and check the current figure when a block nears 2,000.

## 3. Write the code

- Self-contained embeds: one Embed, scoped styles, one IIFE. No globals.
- Namespace every custom class and JS variable (**flowkit-naming** when the site uses FlowKit).
- Vanilla JS first. Dates and countdowns use timezone-aware ISO strings.
- A bigger job goes to a helper with `worker.md` (see SKILL.md § Who runs the work).

## 4. CMS

- **cms-collection-setup**: collections with static, option and reference fields; check plan limits first.
- **cms-best-practices**: collection structure and relationships for the plan's limits.
- **bulk-cms-update**: validate the data against the collection schema and preview the diff. The batch create or update runs only after the typed confirmation word; rollback is available.

## 5. Change, then verify

- Show what will change, get the typed confirmation word for any site-level code change, bulk CMS change or delete, then the main session runs the MCP operations.
- Publish to staging (audit-publish playbook) and check the behaviour there, never in the Designer preview.
- Before the build goes to the QA Gate, or to Checkpoint B where the brief names one, run `code-minimalism-review` and `code-quality-review` on the diff.

## 6. Hand over

Client setup steps in plain words: where each piece goes, what to publish before testing, what to watch for, and what the code does and doesn't handle.
