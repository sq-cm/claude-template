# Make brand images

Commercial stills for a marketing channel: thumbnails, blog featured images, social formats, ad images, icon sets, patterns, restored photos.

## Tool

Gemini CLI with the nanobanana extension. It is a Gemini CLI extension, not a vault skill; install paths are in [`Resources/Onboarding/dependencies.md`](../../../../Resources/Onboarding/dependencies.md). If it is missing, say so and stop: there is no other image route.

| Command | Use |
|---|---|
| `/generate` | a new image from a prompt |
| `/edit` | change an existing image in place |
| `/icon` | icons and icon sets |
| `/diagram` | diagram-style graphics |
| `/pattern` | repeating patterns and textures |
| `/restore` | repair an old or damaged photo |
| `/story` | a short sequence of related images |

Flags: `--count` for options, `--styles` for style variants, `--aspect` for the platform's ratio.

Run every command as one shell line that starts in the destination folder, `cd "<destination>" && gemini …`, so `./nanobanana-output/` lands there, then check the vault root for a stray `nanobanana-output/` (see the studio rules in `SKILL.md`).

## Before generating

1. **Confirm the brief.** Platform and format, audience, brand context (palette, type, approved references), mood, and whether any text appears in the image. Missing brand context is one clarifying question.
2. **Brainstorm directions.** Before spending quota, set out a few distinct directions (subject × style × mood) and pick one or two. Use the `brainstorming` skill for a bigger set.
3. **Write the prompt in this order:** subject → style → mood → technical specs (aspect, lighting, lens or render style) → exclusions.
4. Where the brief names Checkpoint A, take the prompt shape to it.

## Guardrails

- **Text in the image.** In-image text quality depends on the model tier. As of 12/11/2026, Google states that Nano Banana Pro renders legible in-image text and that Nano Banana 2.1 has improved text rendering, and makes no such claim for the legacy `gemini-2.5-flash-image`. On a tier without that claim, add "no text" to the prompt unless text is asked for, and set any text in post. Check every generated letter before delivery.
- **Style, not artists.** Describe a style ("loose watercolour, muted earth tones"); never name a living artist.
- **Model tier.** Use the extension's standard model by default. Move to a higher tier only when asked or when the output quality needs it, and say so.
- **Policy and quota.** Flag a request likely to hit content policy before running it. Use `--count` deliberately; options cost quota.

## Iterate

Change one variable per run and log each run (tool, prompt, seed and settings, assessment, next note). Use `/edit` for a fix to an image that is nearly right rather than regenerating.

## Deliver

Run the `verification-before-completion` skill on the set before handing it over.

- **Filenames** follow the project's convention, or `<project>-<asset>-<platform>-<vNN>` when there is none.
- **Alt text** for every image, describing what is shown and why it matters on the page. Alt text, filename conventions and Open Graph specs are worked out with @{SEOSpecialist} when the image goes on a site.
- **Brief match:** the picks fit the brief's platform, format and mood.
- **Reply** with the picks, the files, the prompt log path, and who receives them next (the project folder, the `webflow` skill for a site, or the motion playbook for animation).

## Done when

The picked images are in the destination folder with their filenames, alt text and prompt log, and every gap is named.
