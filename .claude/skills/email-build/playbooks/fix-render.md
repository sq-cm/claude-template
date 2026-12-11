# Fix an email that renders wrong

1. **Name the client.** Which client, version and platform shows the fault: classic Outlook for Windows, new Outlook, Gmail web or app, Apple Mail, Outlook.com, Samsung Mail, Yahoo Mail. A screenshot from a render run or a seed send is the evidence; without one, ask for it.
2. **Trace the cause.** The usual ones:
   - Gmail stripped a `<style>` block or clipped the email at 102KB
   - classic Outlook's Word engine ignored a property (padding on some elements, background images, `max-width`, rounded corners)
   - a CSS property that the client doesn't support (check Can I Email)
   - dark-mode colour inversion in Apple Mail or Outlook
   - an ESP rewrote the markup on upload
   If the cause still isn't clear after one pass, run the `diagnosing-bugs` skill: a minimal repro in the failing client first, then the hypotheses.
3. **Propose the fix.** The smallest change that follows the build standards: an MSO conditional, a VML fallback, an inlined style, a ghost table. Say which clients it affects.
4. **Check nothing else broke.** Re-run the code checks in [preflight.md](preflight.md). The render check that proves the fix runs in the main session.
