# .claude/skills

Vault-local skills ship with the template. Plugin-provided skills require external plugins (see onboarding).

## Learn page touchpoint (per-adoption)

The operator-facing catalog on the Learn page (`SLASH_COMMANDS` array in
`Resources/Learn/index.html`) must be reconciled on every catalog-visible
change — adding or removing a skill here, a command in `.claude/commands/`,
or an output style in `.claude/output-styles/`. Three co-edits move together:
the array entry (`type: "skill"`, `"command"`, or `"style"`), the
"NN entries across N categories" summary line in the same file, and the
`const LAST_SYNCED` date stamp. The catalog is curated, not a directory
mirror — plumbing skills are deliberately omitted and marketplace-plugin
skills deliberately included (any `plugin: true` entry must map to a live
`enabledPlugins` entry in `.claude/settings.json`) — so reconcile
deliberately rather than syncing counts. Validator Check 17 backstops
the parity dimension mechanically — a catalog-visible change that skips the
disk-side co-edit warns, and deliberate omissions live in `LEARN_OMITTED` in
`Vault/Scripts/validate.sh`, each with a reason. Check 17 also warns on the
other two co-edits — the summary line and `LAST_SYNCED` — against the live
entry count and the file's last commit date respectively; this section
remains the *why* behind keeping all three in sync.

---

## Vault-Local Skills

Skills installed in this directory. Each is a SKILL.md-based capability invocable via the Skill tool or `/skill-name` slash command — except skills whose frontmatter sets `disable-model-invocation: true`, which only start when the user types `/skill-name`; their rows below say "explicit … invocation only".

| Skill | Purpose | Primary users |
|-------|---------|--------------|
| `advisor-checkpoint` | Fill-in form for a Checkpoint A or B request to the Senior Adviser, and the shape of his reply; the Advisor Checkpoints SOP owns the rules, this skill holds the form | Orchestrator (the Senior Adviser reads it by path) |
| `ai-film` | Studio rules and job menu for AI-film work on Higgsfield — bibles, character and location references, video prompts, continuity checks; a short `SKILL.md`, `worker.md` for batch helpers, `playbooks/` and `references/` templates; names which drop-4 skill does each job | Main session (plain helpers for batches) |
| `analytics-reporting` | Studio rules for tracking plans, dashboards and structured performance reports across channels; connector data and live pages come from the main session, never a helper's own fetch | Orchestrator; plain helpers for full reports |
| `brainstorming` | Structured creative ideation before feature or content work | All |
| `brand-strategy` | Studio rules for brand positioning, voice architecture, messaging frameworks, audience segments and campaign territories; claims go to the `legal-copy` review job | Orchestrator; plain helpers for full builds |
| `brand-visuals` | Studio rules and job menu for commercial brand images and brand motion — AI images through Gemini CLI and nanobanana, AI-video prompts and finishing specs a person runs, HyperFrames builds; a short `SKILL.md`, `worker.md` for batch helpers, two playbooks (images, motion) | Orchestrator; plain helpers for batches |
| `castkit` | Character reference builder (Joey's Higgsfield drop 4, byte-identical) — face lock, additions, outfit build, outfit replacement, character sheets; photoreal or animated | Via `ai-film` |
| `chat` | Per-conversation folders under `Workspace/Chats/` — start, resume, list, and save a dated chat folder (`CHAT.md` running log + lazily created `outputs/`); while a chat is active, standalone small-work output lands in its `outputs/` instead of `Workspace/Inbox/`; explicit `/chat` invocation only | Everyone (session workflow) |
| `code-minimalism-review` | Over-engineering review of diffs — five tags (delete/stdlib/native/yagni/shrink); findings only, applies nothing (adapted from ponytail, MIT) | Whoever builds through `vault-tooling`, `expo-mobile`, `email-build` or `webflow` |
| `code-quality-review` | Code-diff review for correctness, security, tests and design risk, plus a Spec axis checked against the plan or brief; axes reported side by side, never reranked; findings sorted Act on / Consider / Noted / Dismissed, each (except Dismissed) with its evidence rung; lists findings, applies nothing. Single-reviewer mode runs inline; `panel` mode (one read-only reviewer per axis) is Orchestrator-only. Over-engineering stays with `code-minimalism-review` (synthesised from mattpocock/skills, pstack and addyosmani/agent-skills, all MIT; provenance in `UPSTREAM.md`) | Whoever builds through `vault-tooling`, `expo-mobile`, `email-build` or `webflow`; Orchestrator (panel mode) |
| `content-strategy` | Studio rules for content audits, briefs, editorial calendars and content mix, content models, style guides and content measurement; decides what gets made before anyone writes | Orchestrator; plain helpers for full audits |
| `copywriting` | Studio rules for published copy (ads, landing pages, emails, web, social, scripts) from a confirmed brief; humaniser pass; regulated claims go to the `legal-copy` review job | Orchestrator; plain helpers for longer pieces |
| `diagnosing-bugs` | Six-phase diagnosis loop for hard bugs and performance regressions — red-capable feedback loop before any theory, minimised repro, 3–5 falsifiable hypotheses, `[DEBUG-…]`-tagged logs, root-cause fix behind a regression test at a real seam, cleanup; adds rules to stop the line, treat error output as data, suspect stale state after a restart, and write the premise down after two failed fixes (adapted from mattpocock/skills @ `49dd158`, with grafts from addyosmani/agent-skills @ `aeac41d` and pstack @ `837067b`; all MIT, see `UPSTREAM.md`) | Whoever builds through `vault-tooling`, `expo-mobile`, `email-build` or `webflow` |
| `dispatching-parallel-agents` | Launch independent sub-agents in parallel for multi-track tasks | Orchestrator only (depth-1 wall — a helper or persona needing fan-out returns a spec to the Orchestrator) |
| `email-build` | Studio rules and job menu for HTML email builds — design to production HTML across Outlook, Gmail and Apple Mail, ESP templates (Klaviyo, Mailchimp, Campaign Monitor), pre-send preflight, render fixes; a short `SKILL.md`, `worker.md` for build helpers, three playbooks; code patterns in `email-build-standards.md` | Orchestrator; plain helpers for full builds |
| `expo-mobile` | Studio rules and job menu for iOS and Android apps with Expo and React Native — screens, navigation, native modules, SDK upgrades, EAS Build, Submit and Update, store preparation, debugging; nothing is built, submitted or pushed without the user's yes; a short `SKILL.md`, `worker.md` for build helpers, four playbooks | Orchestrator; plain helpers for bigger builds |
| `find-skills` | Discover and recommend installable agent skills from the skills.sh ecosystem (`npx skills find`) — vault adaptation: project-level installs stay maintainer-gated, never `-y` (vendored from vercel-labs/skills @ `773fb2c`); explicit `/find-skills` invocation only | User |
| `grill-me` | Interview user relentlessly to surface full requirements before work starts | Orchestrator (default intake for non-trivial requests) |
| `handoff` | Writes a compact handoff document of the current conversation to the OS temp directory for another agent on the same machine — save-only, machine-local, no load side; explicit `/handoff` invocation only. For cross-machine resume use the vault's `/handoff-save` + `/handoff-load` commands (`Vault/Logs/Handoffs/`) (vendored from mattpocock/skills) | User |
| `happydirector` | Happy Wan video director (Joey's Higgsfield drop 4, byte-identical) — VFX-heavy, story-specific clips up to 45s | Via `ai-film` |
| `humaniser` | Rewrite AI-sounding prose to read as natural human writing | Whoever writes through `copywriting` or `content-strategy` |
| `hyperframes` | HTML/CSS→deterministic MP4 composition authoring — title cards, captions, audio-reactive pieces, scene transitions (vendored from heygen-com/hyperframes @ `8fcbb63`, Apache 2.0; LICENSE in folder) | `brand-visuals` |
| `hyperframes-cli` | HyperFrames dev loop — init, lint, inspect, preview, render, doctor via `npx hyperframes` | Via `brand-visuals` |
| `hyperframes-media` | HyperFrames asset preprocessing — TTS (Kokoro), transcription (Whisper), background removal (u2net) | Via `brand-visuals` |
| `improve` | Read-only codebase auditor and implementation-plan generator — surveys a repo as a senior adviser, produces prioritised self-contained plans for executor agents to implement; never modifies source code itself | Orchestrator (meta-op — runs on the Orchestrator session, not routed; `Vault/Plans/` are internal artefacts, not Deliverables; see AGENTS.md § Orchestrator-Only Operations) |
| `legal-copy` | Studio rules for drafting legal copy (privacy policies, T&Cs, NDAs, cookie notices, MSA/SOW templates) and reviewing others' claims across AU, US and EU; verbatim disclaimer, no legal advice, stop-and-flag triggers, the Orchestrator pre-fetches current law; a review runs in a fresh helper that did not write the copy | Plain helpers only |
| `link-folder` | Add, list or remove per-clone links in `Workspace/` to folders outside the vault (`ln -s` on macOS and Linux, junctions on Windows); the person types the path, nothing is auto-detected, and remove deletes only the link | All; offered by `/onboard` Step 2 |
| `magicut` | MAGI-2 video prompt director (Joey's Higgsfield drop 4, byte-identical) — multi-shot prompts with per-shot lens and height changes | Via `ai-film` |
| `market-research` | Studio rules for market sizing, audience insight, primary research design, competitor tracking and background briefs on unfamiliar topics; Confirmed / Inferred / Speculative labels on competitor findings; the main session fetches live pages | Orchestrator; plain helpers for full studies |
| `motiondojo` | Genjutsu motion-transfer prompt director (Joey's Higgsfield drop 4, byte-identical) — movement from a reference video onto new characters in a new world | Via `ai-film` |
| `prompt-review` | One-pass prompt diagnosis and rewrite against the prompt formula cheat sheet (5 slots + a finish line, read at runtime as single source of truth) — explicit `/prompt-review` invocation only; inline pre-routing utility in the grill-me class (conversational output, never a Deliverable, QA-exempt) | Orchestrator (pre-routing) |
| `prototype` | Build and iterate on interactive HTML/CSS/JS prototypes | Orchestrator; plain helpers |
| `qualify-brief` | Qualifies a client brief or RFQ before scoping — stated / implied / absent, unstated assumptions, fatal / significant / manageable gaps, scope edges, commercial risk signals (no financial modelling) and a Go / Go-with-conditions / No-go recommendation in an eight-section qualified brief; a short `SKILL.md`, `worker.md` for big-RFQ helpers, one playbook | Orchestrator; plain helpers for big RFQs |
| `queue` | Set up a session queue: big work run as parts, each in a fresh session that starts the next; writes `Vault/Queues/<date>-<slug>.md` from its template and launches the first session (app tool → Orca → paste text) | Orchestrator only |
| `review-claudemd` | Transcript-mined AGENTS.md review — extracts recent session transcripts (zero-dep Node script; hook noise stripped, secrets redacted), fans out analysts across five lenses (violated / missing-local / missing-global / outdated / friction), writes a report-only findings file to `Vault/Plans/` for maintainer review; never edits any AGENTS.md or CLAUDE.md (idea from ykdojo/claude-code-tips @ `0307d5c`) | Orchestrator (meta-op — explicit `/review-claudemd` invocation only; see AGENTS.md § Orchestrator-Only Operations) |
| `scenecraft` | Scene plate builder (Joey's Higgsfield drop 4, byte-identical) — environment plates, people-in-scene plates, coverage sets, plate edits, first frames for video | Via `ai-film` |
| `seedance-bilingual-director` | Seedance video prompt director for stylised/animated looks (cartoon, manga, claymation, mixed-media) — bilingual EN+ZH JSON output, dialogue-heavy scene support; **stylised/bilingual counterpart to `shotcaller`** (photoreal/live-action) | Via `ai-film` (`playbooks/video-prompt.md`) |
| `seo` | Studio rules for SEO strategy, technical audits, keyword research and search analytics across organic and AI search; the main session fetches live pages | Orchestrator; plain helpers for full audits |
| `shotcaller` | Seedance 2.0/2.5 cinema director (Joey's Higgsfield drop 4, byte-identical) — narrative, commercial, dialogue, lipsync and extension prompts; Element-handle-first tagging | Via `ai-film` |
| `social-publishing` | Studio rules and job menu for organic social publishing — ready-to-post packages, post-level scheduling calendars, captions adapted from approved copy or a confirmed content brief, community reply drafts, single-post boosts; a short `SKILL.md`, `worker.md`, two playbooks; never posts, schedules or takes credentials itself | Orchestrator; plain helpers for calendars |
| `story-bible-builder` | Interview-driven builder for a standalone story canon document, used before a production exists (Joey's Higgsfield drop 4, byte-identical) | Via `ai-film` |
| `teach` | Personal-tutor skill — runs inline by the Orchestrator (named in AGENTS.md § Identity; exempt from routing and tracking; its output is personal learning, never client work or a rule file, so the Advisor Checkpoints SOP gives it no review); teaches any topic across stateful sessions with lessons, reference docs, and learning records stored git-ignored under `Vault/Learning/<topic>/`; explicit `/teach` invocation only | Orchestrator |
| `using-superpowers` | Establishes how to find and use skills, repos, and tools at session start | Orchestrator |
| `ux-design` | Studio rules and job menu for UX design — user research and usability testing, journey maps and flows, information architecture, wireframes, interaction design, design-system component specs, WCAG AA accessibility, annotated Figma handoffs; Figma operations run in the main session; a short `SKILL.md`, `worker.md` for helpers, four playbooks | Orchestrator; plain helpers |
| `vault-tooling` | Studio rules for the vault's own tooling — Claude Code hooks, MCP server setup, settings, shell scripts, git hooks, the validator and its regression tests; a short `SKILL.md` and `worker.md` for build helpers | Orchestrator; plain helpers for larger builds |
| `verification-before-completion` | Final self-check before claiming work is done | All (mirrors Checkpoint B intent) |
| `visual-direction` | Studio rules and job menu for visual direction — distinct directions from positioning and campaign territories, the look of screens, visual briefs for `brand-visuals`, `webflow`, `email-build` and `expo-mobile`, holistic visual reviews; a short `SKILL.md`, `worker.md` for helpers, three playbooks | Orchestrator; plain helpers |
| `voicesheet` | Speaking video character reference builder for Seedance (Joey's Higgsfield drop 4, byte-identical) | Via `ai-film` |
| `wait-what` | User-fired interjection when a reply did not land — re-pitches the last message with a little context, in ASD-STE100 Simplified Technical English, using the ubiquitous language from the current project's `CONTEXT.md`; explicit `/wait-what` invocation only (adapted from mattpocock/skills) | User |
| `webflow` | Studio rules and job menu for Webflow sites — custom code embeds, CSS and JS, Designer changes, CMS collections and bulk updates, site, accessibility, asset and link audits, safe publishing, React code components and the Webflow CLI; every Webflow MCP operation runs in the main session; a short `SKILL.md`, `worker.md` for code helpers, three playbooks | Orchestrator; plain helpers for code |
| `write-a-skill` | Create or improve SKILL.md skill files | Orchestrator |
| `writing-for-agents` | Reference for writing any document an agent reads (skills, AGENTS.md/CLAUDE.md, SOPs, persona files): context pointers, the two loads, the information hierarchy, completion criteria, leading words, pruning; to scaffold a new skill, start at `write-a-skill`, which points here (vendored from mattpocock/skills @ `49dd158`, MIT; adaptations in its `UPSTREAM.md`) | Orchestrator |
| `writing-plans` | Write an implementation plan from a spec before touching code | All |

---

## Plugin-Provided Skills

These skills are not stored in this directory. They are provided at runtime by marketplace plugins — the canonical, current roster is `.claude/settings.json` `enabledPlugins` (do not restate it here; it drifts as plugins are added or removed). Fresh clones auto-install the declared plugins after a one-time trust prompt; `.claude/commands/onboard.md` Step 7 is the manual fallback. A plugin's skills will not work without that plugin installed — run `/plugin` to see what is currently active and what each installed plugin provides.

The superpowers-derived skills in this folder (`brainstorming`, `dispatching-parallel-agents`, `using-superpowers`, `verification-before-completion`, `writing-plans`) are vendored copies — they need no plugin, and the `superpowers` plugin is deliberately not in the roster (plan 060).

---

## Notes

- **Frontmatter standard.** Every vault-local `SKILL.md` carries a YAML frontmatter block with, at minimum, the two **required** keys `name` (must equal the skill's folder name) and `description`. The following keys are **allowed when functional** — keep them only where they change runtime behaviour: `disable-model-invocation`, `argument-hint`, `allowed-tools`. A `license` key (optionally with a `metadata` block) is **kept only as upstream attribution** for a vendored skill — never as cosmetic residue. Cosmetic keys (`version`, `compatibility`, and a bare `license` with no attribution to preserve) are not house-standard and should not be added. A description that declares itself an explicit-invocation tool must carry disable-model-invocation: true — Check 11 asserts the pairing.
- Before committing template changes, run `Vault/Scripts/validate.sh` — the read-only consistency checker for persona roster, token references, tool lists, doc counts, and seed files.
- Vault-local skills are available immediately in any session — no plugin required
- Plugin-provided skills require their plugin — auto-installed via `.claude/settings.json`; manual fallback in `.claude/commands/onboard.md` Step 7
- Skill files follow the SKILL.md format — see `write-a-skill` for authoring guidance
- To add a new vault-local skill: drop a valid SKILL.md directory here; it becomes available in the next session
- Version pinning: a vendored or adapted skill records its source repo, commit and the vault's changes in an `UPSTREAM.md` beside its `SKILL.md`.
