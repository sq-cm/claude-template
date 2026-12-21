# Wireframes and handoff

For user flows, wireframes, interaction and component behaviour, design-system components, accessibility spec notes and the handoff. Hard rules are in [../SKILL.md](../SKILL.md); they apply here.

## Before starting

Brand foundations and, where it exists, the visual direction from the `visual-direction` skill are in hand (SKILL.md § Intake). Plan the handoff brief and the approach with `writing-plans` before wireframing.

## User flows

Step-by-step diagrams of how a user moves through a task (for example "contact form submission" or "service page to enquiry"), with decision points, error states and exit paths.

## Wireframes

- **Low fidelity:** greyscale and stripped back, showing hierarchy, component placement and content blocks. Used for internal alignment before any visual polish. Don't let a wireframe look like a visual design comp: visual fidelity hides unresolved structural questions.
- **High fidelity and prototypes:** detailed layout, component behaviour, breakpoint specs and prototype flows for key journeys, written as a local spec. The main session writes the Figma file from it (frames, auto-layout, components, variants, prototyping; Figma AI where it speeds up hi-fi production), applying the `visual-direction` skill's visual brief for the look. This is the primary handoff artefact for the build. When stakeholders need to feel a flow before Figma hi-fi, especially a navigation-heavy or multi-state one, use the `prototype` skill.
- **Content hierarchy:** what appears first, what is secondary, how attention moves down the page.
- **Placeholder UX copy:** labels, CTAs, error messages and microcopy as directional scaffolding, decided before the copy is written and in step with the `content-strategy` and `copywriting` skills. LLM variations can help pick a placeholder; the final words come from `copywriting`.
- **Images:** specify placement, dimensions and aspect ratio for the `brand-visuals` skill, and nothing about how the image looks.
- **No style direction?** Avoid the looks banned in [Frontend Design Defaults](../../../../Resources/Build%20Standards/frontend-design-defaults.md); brand guidelines, a design system or the house style override it.

## Interaction and component behaviour

Document what components do, not just how they look:

- states: hover, focus, active, disabled; error, empty and loading states; skeleton screens;
- form behaviour and validation, conditional visibility, transition logic;
- microinteractions: feedback, animation timing and the reason for each transition;
- mobile first: touch target size, thumb zones, swipe conventions;
- responsive behaviour at each breakpoint: what collapses, reorders or hides.

**Design-system components:** for a component library, specify each component's purpose, variants, states, behaviour and accessibility needs. Token values for colour, type and the visual style come from `visual-direction`.

## Accessibility spec notes

Required in every handoff. In the spec or a companion doc: focus order, ARIA label requirements, colour contrast targets, keyboard navigation patterns, touch target sizes, and responsive behaviour. Before handoff, check the notes for completeness against current WCAG AA (an LLM pass can help; the criteria are the check). Flag any colour or type choice that fails the floor back to `visual-direction`.

## Consent and privacy screens

List every consent flow, cookie banner and privacy UX string for the main session, which sends them to the `legal-copy` **review** job in a fresh helper before handoff.

## Handoff

- **Interaction annotations:** what each component does (hover states, transitions, conditional visibility, form behaviour, error states). The main session adds them to the Figma annotation layer, using Figma's native Dev Mode annotations; annotation plugins are optional.
- **Handoff brief:** a short document with each spec: page purpose, user flow context, key edge cases, breakpoint priorities and accessibility requirements. The spec is where build questions start, not the final word.
- **The build skill:** `webflow` for Webflow sites (the main build input), `email-build` for emails, `expo-mobile` for apps. The spec stays within what the platform can build.
- **Figma operations:** list each one (file, frame, operation) for the main session. Without a paid Figma plan, the local spec and handoff brief are the handoff.
