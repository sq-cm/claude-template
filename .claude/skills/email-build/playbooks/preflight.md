# Pre-send preflight

Run this before any build is called done, and before the QA Gate or any Checkpoint B the brief names.

## Code checks (anyone can run these)

- [ ] File weight stays under Gmail's 102KB clip limit.
- [ ] Every link resolves and goes where the copy says. No `#` placeholders left.
- [ ] Every merge tag uses the ESP's syntax and has a fallback value where the ESP supports one.
- [ ] No spam-trigger markup: no hidden text blocks, a sensible image-to-text ratio, no image-only email.
- [ ] Classic Outlook fallbacks are in place for anything Outlook can't render (gradients, background images, rounded buttons).
- [ ] Alt text is meaningful on content images and empty on decorative ones.
- [ ] Layout tables carry `role="presentation"`.
- [ ] The plain-text version matches the HTML copy, with links in `(URL)` form.
- [ ] The four deliverables from the build standards are all there.

## Render checks (main session only)

A helper can't do these. It lists them as open in its reply.

- Render previews in Litmus or Email on Acid across the client list: classic Outlook for Windows, new Outlook for Windows (its own client), Outlook.com, Gmail (web and app), Apple Mail (macOS and iOS), Samsung Mail and Yahoo Mail.
- No render tool available: ask the user for a seed-list send to real accounts.
- Neither is possible: report the email as untested, with the gap named. A render-tool purchase can be suggested to the user.
- A test send from the ESP to confirm merge tags fill in.

## Report

List each check as passed, failed (with the fix) or open (with why).
