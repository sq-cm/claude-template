# Content architecture

For content models, taxonomy, style guides, content-level messaging architecture and content governance. Hard rules are in [../SKILL.md](../SKILL.md); they apply here.

## Content models

- Define each content type by its fields and components: name, field type, required or optional, character limits, allowed values, and how it relates to other types.
- Add the page structure requirements: which components appear, in what order, and what each must communicate. Wireframes and layout go to the `ux-design` skill.
- The spec is implemented by the main session through the `webflow` skill. Never touch the CMS.

**Success signal:** the spec can be implemented through the `webflow` skill without a clarification call.

## Taxonomy

- Categories, tags and their rules: what each means, who applies it, and how many a piece may carry.
- Tie the taxonomy to the pillar and cluster plan ([editorial-calendar.md](editorial-calendar.md)) and to navigation needs.

## Messaging architecture

- The value proposition hierarchy, key claims and proof point mapping at the content level.
- Derived from the Messaging Framework produced by `brand-strategy`. Operationalise it; never author the source claims (hard rule 7).
- Any claim in a regulated category routes to the `legal-copy` review job (hard rule 8).

**Success signal:** anyone producing content can pass the "does this piece match the message?" test.

## Style guide

- Structural conventions: headings, length ranges, formatting, linking.
- Sourcing standards: what counts as a source and how it is cited.
- Claim verification: how a claim is checked and recorded before publishing.
- AI-draft review protocol: how AI-assisted drafts are checked for accuracy, sourcing and voice before they go further.
- Voice rules come from the `brand-strategy` Brand Voice Document; the style guide applies them, it doesn't redefine them.
- A style guide that touches a regulated category routes to the `legal-copy` review job before use.

**Success signal:** a new contributor can produce on-brand content without asking first.

## Governance

- Content lifecycle: who owns each type, review intervals and the trigger for an update.
- Deprecation: when a piece is retired and how (feeds the audit's cut and consolidate recommendations; redirects follow hard rule 10).
- Localisation scope: which content is localised, into which locales, and who reviews it.
