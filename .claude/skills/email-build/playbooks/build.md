# Build an email from a design

## Before writing HTML

1. **Check the design handoff.** Layout comps usually come from the `ux-design` spec and the `visual-direction` brief. The best input has comps for classic Outlook for Windows, new Outlook for Windows, Gmail web and Apple Mail on iOS. If there is only one screenshot, ask how each element should fall back, and ask for the Figma file so CSS properties can be checked against email-safe support.
2. **Check the copy.** Alt text and fallback copy come from the `copywriting` skill. Missing copy is a question, not a placeholder you invent.
3. **Pick the layout pattern from the audience's client mix**, not from what is fashionable:
   - fluid percentages for simple single-column sends
   - hybrid ("spongy") layout with ghost tables when classic Outlook matters (the standard's multi-column grid section)
   - media-query responsive with graceful degradation when the mix is mostly modern mobile clients
4. **Plan the ESP templating** (below), the inline-CSS approach and the Outlook fallbacks. Where the brief names Checkpoint A, the main session takes this plan to it before any helper starts; a helper's kickoff already carries the approved approach, so a helper follows it and skips steps 3 and 4.

## ESP syntax

| ESP | Personalisation | Structure |
|---|---|---|
| Mailchimp | merge tags, `*\|FNAME\|*` | editable regions; coded templates, not drag-and-drop |
| Klaviyo | Jinja-style tags, `{{ first_name }}`; conditionals `{% if %}` | dynamic blocks; flow templates differ from campaign templates |
| Campaign Monitor | its personalisation tags | editable region markup; the unsubscribe tag in the standards |

Another ESP (HubSpot, Salesforce Marketing Cloud, Pardot): flag it before building. The patterns carry over, but the build needs that platform's reference material first.

## While building

- Follow the build standards' code baseline in order: head meta tags, MSO settings block, fonts for non-MSO clients, CSS resets, Outlook overrides, body tag, preheader.
- Tables for layout, with `role="presentation"`. Inline CSS. MSO conditional comments and VML for Outlook-only fixes. Hosted image URLs.
- Accessibility: meaningful alt text, a real heading order, colour contrast that doesn't depend on images loading.
- Dark mode: nothing may break when Apple Mail or Outlook inverts colours. Don't design for it beyond that.

## Done when

- The four deliverables in the standards' "Deliverables Standard" exist: the HTML, the plain-text version, `previews.html` and `images.zip`.
- The preflight has run ([preflight.md](preflight.md)).
- Every gap and every design change is listed.
