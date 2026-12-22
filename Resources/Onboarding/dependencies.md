# Onboarding — External Tool Dependencies

Lists the external tools each persona or skill needs to produce work. Read it before invoking one on a fresh clone. A missing Required tool blocks delivery. Living doc — update it when a toolchain changes.

**Version drift.** MCP servers and CLI extensions change upstream without notice. Treat this as a pointer, not a pinned spec. If a tool behaves oddly, re-check the vendor docs linked below before debugging Claude Code.

## Inventory

| Persona or skill | Tool | Type | Required/Optional | Where to get | If missing |
|---|---|---|---|---|---|
| `webflow` skill (main session) | Webflow MCP server (`https://mcp.webflow.com/mcp`) | MCP server | Required | Vendor docs: https://developers.webflow.com/data/docs/ai-tools — MCP URL is fixed by Webflow; configure as a remote MCP in Claude Code | The main session stops and tells the user; no manual UI fallback |
| `context-mode` plugin (every session) | Node.js | CLI extension | Required | nodejs.org — the plugin starts its MCP server with `node`; release 2.2.21 declares Node.js 24.15.0 or later | The plugin's `ctx_*` tools are unavailable |
| `brand-visuals` skill (images) | Gemini CLI + nanobanana extension (a Gemini CLI extension, not a vault skill) | CLI extension | Required for images | Gemini CLI: https://github.com/google-gemini/gemini-cli · nanobanana extension install per its README | No image generation; the skill says so and stops |
| `brand-visuals` skill (motion) | Runway / Kling / Pika (named AI video tools) | SaaS subscription | Optional (any 1 from set) | Vendor sites; paid subscriptions (runwayml.com, kling.ai, pika.art) | A person runs the skill's AI-video prompts in their own account; without one, the AI-video lane is unavailable |
| `brand-visuals` skill (motion) | After Effects OR Premiere OR DaVinci Resolve | Desktop app | Optional (any 1) | Adobe Creative Cloud (adobe.com) or Blackmagic Design (blackmagicdesign.com) | A person runs the skill's finishing spec in their own app; without one, raw footage can't be finished |
| `brand-visuals` skill (motion) | HyperFrames (`npx hyperframes`) | CLI extension | Optional | github.com/heygen-com/hyperframes — Node.js 22+ and FFmpeg required; `python3` with NumPy only for audio-reactive data extraction | Programmatic motion-graphics lane unavailable; the other motion lanes are unaffected |
| `brainstorming` skill (visual companion) | Node.js | CLI extension | Optional | nodejs.org | No browser mock-ups; the brainstorm carries on in chat |
| `happydirector` skill (render review) | FFmpeg | CLI extension | Optional | ffmpeg.org | Frame sheets can't be built, so a render can't be reviewed frame by frame |
| `find-skills` skill | `npx skills` (Node.js) | CLI extension | Required | nodejs.org | Skill search and install unavailable |
| `review-claudemd` skill | Node.js 18+ | CLI extension | Required | nodejs.org | Past conversations can't be extracted, so the review can't run |
| `ux-design` skill | Figma | SaaS subscription | Required | figma.com — paid plan (Professional or higher) | Figma handoff cannot be written; the skill's output stays a local spec and handoff brief; flag at intake |
| `ux-design` skill | FigJam | SaaS subscription | Optional (available on all Figma plans; Starter is limited in file count) | figma.com — included with every plan, Starter included | Journey mapping and affinity mapping degrade to text-only |
| `ux-design` skill | Maze / Lyssna / UserTesting | SaaS subscription | Optional (any 1) | Vendor sites; paid subscriptions (maze.co, lyssna.com, usertesting.com) | Usability testing degrades to heuristic evaluation only |
| `ux-design` skill | Contentsquare (formerly Hotjar) | SaaS subscription | Optional | contentsquare.com — Hotjar merged into the Contentsquare Group on 01/07/2025; new sign-ups go to Contentsquare | Behavioural analytics unavailable; rely on GA4 |

## Type definitions

| Type | Definition |
|---|---|
| MCP server | A Model Context Protocol server that Claude Code connects to at runtime to call external APIs or tools via structured tool calls. |
| CLI extension | A command-line tool or plugin installed locally that a persona or skill invokes during generation tasks (e.g., Gemini CLI with a named skill extension). |
| API model | A specific AI model accessed via an authenticated API; availability depends on account tier or billing status with the model provider. |
| SaaS subscription | A cloud-hosted platform requiring a paid or free-tier account; accessed via browser or native app; not installed into Claude Code directly. |
| Desktop app | A locally installed application required to process or finish deliverables; cannot be substituted with a cloud alternative without changing the workflow. |

## How to populate or extend

Adding a tool:

1. Add a row to the Inventory table above.
2. Update the persona's Runtime requirements callout (`.claude/agents/[role-slug].md`) or the skill's `SKILL.md` or playbook to match — the inventory and that file must agree on tool, type, and Required/Optional status.
3. If Required, make sure the If missing behaviour is reflected in the persona's escalation logic or the skill's rules.

Same two-file rule applies when removing a tool or flipping Required ↔ Optional. Update the inventory and that file in the same commit.
