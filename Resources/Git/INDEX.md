# Resources/Git — Repo Index

_Use this index to find relevant repos for a task. Max 3 repos per task consultation._

---

## Domain Index

> **Empty by design on fresh clones.** Repo consultation is a no-op until this index is populated — the Orchestrator narrates the skip and proceeds with checkpoint-eligible work. To add repos, see the [Repo Setup SOP](../SOPs/Repo%20Setup%20SOP.md) and the example entries in [IMPORT.md](IMPORT.md). Audits should not flag an empty index as a defect.

| Repo | Description | Tags | GitHub URL |
|------|-------------|------|------------|
| `ponytail` | YAGNI decision ladder + minimalism-review patterns for coding agents. Reference-only, no local clone — adopted 2026-07 as code-minimalism-standard + code-minimalism-review skill. | `best-practices, claude-code, skills` | https://github.com/DietrichGebert/ponytail |
| `andrej-karpathy-skills` | Karpathy LLM-coding behavioural guidelines. Reference-only, no local clone — surgical-changes rule adopted 2026-07 into AGENTS.md § Engineering Defaults. | `best-practices, skills` | https://github.com/multica-ai/andrej-karpathy-skills |
| `mattpocock/skills` | Matt Pocock's skill collection (`skills/<category>/<name>/SKILL.md`). Reference-only, no local clone — upstream for the vendored grill-me, handoff, prototype, teach and wait-what skills; all five resynced and pinned at 49dd158 on 14/10/2026 (plan 150; earlier syncs: plans 135 and 136 at c55ee46, teach at 272f99b); write-a-skill was deleted upstream and stays frozen. Upstream's per-skill `agents/openai.yaml` (Codex metadata) is not vendored for any of the five. grill-me vault adaptations: `.claude/skills/grill-me/UPSTREAM.md`. `skills/engineering/code-review` at 49dd158 is one of the three sources of the vault-synthesised code-quality-review skill (plan 149; provenance in `.claude/skills/code-quality-review/UPSTREAM.md`). diagnosing-bugs adapted at 49dd158 (plan 151), with grafts from addyosmani/agent-skills and pstack; vault adaptations: `.claude/skills/diagnosing-bugs/UPSTREAM.md`. writing-for-agents vendored 15/10/2026 at 49dd158 as its own skill (plan 153; adaptations: `.claude/skills/writing-for-agents/UPSTREAM.md`); the frozen write-a-skill points to it. | `skills, workflows` | https://github.com/mattpocock/skills |
| `blader/humanizer` | AI-writing-pattern removal skill based on Wikipedia's "Signs of AI writing". Reference-only, no local clone — upstream for the vendored humaniser skill; resynced to v3.1.0 on 29/09/2026 (plan 138). Vault adaptations: `.claude/skills/humaniser/UPSTREAM.md`. | `skills, content` | https://github.com/blader/humanizer |
| `ai-cinema-skills` (Joey / AI Cinema) | **Not a git repo** — skill drops distributed as downloadable files. Upstream for `castkit-v1`, `scenecraft-v1`, `shotcaller-v2`, `magicut-v1`, `happydirector-v1`, `motiondojo-v1`, `voicesheet-v1` and `story-bible-builder`, all from drop 4 (page updated 09/12/2026, adopted 11/12/2026, plan 234). Drops 3.0, 2 and 3 (PRs #197, #260/#261, #288) supplied skills drop 4 replaced. Each skill's `UPSTREAM.md` records its source and version; there is nothing to `git pull`. | `skills, image-gen` | No repo — drop 4 page https://higgsfield.ai/@joeysnoisygroup/blogs/all-my-claude-skills-for-better-prompting · history of earlier drops: [ai-cinema-manifest.md](ai-cinema-manifest.md) |
| `anthropics/commerce-agents` | Anthropic commerce-agent reference. Reference-only, no local clone — consult `plugins/commerce-builder/{commands,skills}`, `docs/safety.md`, `scripts/check.py`, `commerce_common/fencing.py` only; borrowed 10/09/2026 (plan 127): negative routing clauses, command frontmatter, skill-quality WARNs, fetched-content rule. | `best-practices, claude-code, skills` | https://github.com/anthropics/commerce-agents |
| `pstack` (Lauren Tan) | Lauren Tan's engineering skill pack. Canonical home is the `pstack/` folder of `cursor/plugins`; it was read through the mirror `backnotprop/pstack` (canonical plus harness-neutral edits). Reference-only, no local clone — `skills/interrogate/` (rubric, lead-judgment buckets) and `skills/blast-radius/` (evidence ladder) are sources of the vault-synthesised code-quality-review skill, read at canonical 837067b / mirror 1f0f9c3 (plan 149). Provenance: `.claude/skills/code-quality-review/UPSTREAM.md`. `skills/principle-fix-root-causes/` and `skills/principle-attack-the-premise/` (canonical 837067b / mirror 1f0f9c3) are sources of the diagnosing-bugs skill (plan 151; provenance in `.claude/skills/diagnosing-bugs/UPSTREAM.md`). | `skills, best-practices` | https://github.com/cursor/plugins/tree/main/pstack |
| `addyosmani/agent-skills` | Addy Osmani's engineering skill collection. Reference-only, no local clone — `skills/code-review-and-quality/` and `skills/constraint-driven-development/` § Step 6 (guard the bar) are sources of the vault-synthesised code-quality-review skill, read at aeac41d (plan 149). Provenance: `.claude/skills/code-quality-review/UPSTREAM.md`. `skills/debugging-and-error-recovery/` at aeac41d is a source of the diagnosing-bugs skill (plan 151; provenance in `.claude/skills/diagnosing-bugs/UPSTREAM.md`). | `skills, best-practices` | https://github.com/addyosmani/agent-skills |
| `claude-seo` | Free, open-source SEO audits inside Claude Code. Reference-only, no local clone — cited as source material by the seo-specialist persona and brief (plan 172). | `seo, claude-code` | https://github.com/AgriciDaniel/claude-seo |
| `agency-agents` | Repo whose `marketing/marketing-seo-specialist.md` defines an SEO Specialist agent. Reference-only, no local clone — that file is cited as source material by the seo-specialist persona and brief (plan 172): https://github.com/msitarzewski/agency-agents/blob/main/marketing/marketing-seo-specialist.md | `agents, seo` | https://github.com/msitarzewski/agency-agents |
| `webflow-skills` | Official Webflow Agent Skills. Reference-only, no local clone — upstream for the external Webflow skills listed in the webflow-developer persona; skills live under `plugins/webflow-skills/skills/<skill>/SKILL.md`. Persona pin `b6e3c170` is dated 20/04/2026; `main` head on 12/11/2026 was `fd07213` (29/10/2026). No published releases, so pin by commit. | `webflow, skills` | https://github.com/webflow/webflow-skills |


---

## Tag Reference

| Tag | Covers |
|-----|--------|
| `claude-code` | Claude Code CLI itself, official tooling, core platform repos |
| `skills` | SKILL.md-based skill files installable into Claude Code or compatible agents |
| `hooks` | Claude Code hooks (PreToolUse, PostToolUse, SessionStart, etc.) |
| `mcp` | Model Context Protocol servers, clients, and integrations |
| `agents` | Sub-agent and multi-agent orchestration systems and collections |
| `seo` | SEO auditing, content optimization, GEO, local SEO, keyword research |
| `webflow` | Webflow CMS, designer automation, publishing, and component workflows |
| `image-gen` | AI image generation and editing (Gemini, Google, Claude-native) |
| `content` | Content strategy, copywriting, blog creation, and marketing content pipelines |
| `obsidian` | Obsidian vault interaction, Markdown, Bases, and Canvas |
| `api` | Direct API integrations (Anthropic SDK, Google APIs, DataForSEO, GitHub API) |
| `best-practices` | Reference implementations, guides, and curated patterns for Claude Code usage |
| `workflows` | Multi-step orchestration pipelines, session management, and automated task chains |
| `security` | Security hooks, permission hardening, threat databases, safe execution patterns |
| `git-actions` | GitHub Actions, PR automation, CI/CD integration with Claude |
| `ui-ux` | UI/UX design intelligence, design systems, visual styling, and front-end design patterns |
