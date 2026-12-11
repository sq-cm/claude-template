---
name: find-skills
description: Helps users discover and install agent skills on explicit request — "find a skill for X", "install a skill", "is there a skill that can...". Explicit invocation tool — do not fire automatically on ordinary "how do I do X" requests; those follow the normal intake pipeline.
disable-model-invocation: true
---

<!-- Upstream provenance and vault adaptations: see UPSTREAM.md in this folder. Read it before any resync. -->

# Find Skills

This skill helps you discover and install skills from the open agent skills ecosystem.

> **Vault note (this template):** searching and recommending skills is unrestricted, but
> *installing* is not automatic here. Project-level installs land in `.claude/skills/`,
> which is git-tracked template surface — writes there prompt for confirmation by design
> and are a maintainer decision (provenance required, in an UPSTREAM.md beside SKILL.md — see existing skills).
> Prefer presenting the install command and letting the user choose project vs user-level
> (`-g`). Never pass `-y` to skip confirmation on a project-level install.

## When to Use This Skill

Use this skill when the user explicitly asks to find, search for, or install a skill ("find a skill for X", "is there a skill that can...", "install a skill"). Ordinary "how do I do X" or "can you do X" requests follow the normal intake pipeline instead.

## What is the Skills CLI?

The Skills CLI (`npx skills`) is the package manager for the open agent skills ecosystem. Skills are modular packages that extend agent capabilities with specialized knowledge, workflows, and tools.

**Key commands:**

- `npx skills find [query] [--owner <owner>]` - Search for skills interactively or by keyword, optionally scoped to a GitHub owner
- `npx skills add <package>` - Install a skill from GitHub or other sources
- `npx skills update` - Update all installed skills

**Browse skills at:** https://skills.sh/

## How to Help Users Find Skills

### Step 1: Understand What They Need

From the user's request, identify:

1. The domain (e.g., React, testing, design, deployment)
2. The specific task (e.g., writing tests, creating animations, reviewing PRs)
3. Whether this is a common enough task that a skill likely exists

### Step 2: Check the Leaderboard First

Before running a CLI search, check the [skills.sh leaderboard](https://skills.sh/) to see if a well-known skill already exists for the domain. The leaderboard ranks skills by total installs, surfacing the most popular and battle-tested options.

### Step 3: Search for Skills

If the leaderboard doesn't cover the user's need, run the find command:

```bash
npx skills find [query] [--owner <owner>]
```

For example:

- "Find a skill for React performance" → `npx skills find react performance`
- "Is there a skill for PR reviews?" → `npx skills find pr review`
- "Install a changelog skill" → `npx skills find changelog`

### Step 4: Verify Quality Before Recommending

**Do not recommend a skill based solely on search results.** Always verify:

1. **Install count** — Prefer skills with 1K+ installs. Be cautious with anything under 100.
2. **Source reputation** — Official sources (`vercel-labs`, `anthropics`, `microsoft`) are more trustworthy than unknown authors.
3. **GitHub stars** — Check the source repository. A skill from a repo with <100 stars should be treated with skepticism.

### Step 5: Present Options to the User

When you find relevant skills, present them to the user with:

1. The skill name and what it does
2. The install count and source
3. The install command they can run
4. A link to learn more at skills.sh

### Step 6: Offer to Install

If the user wants to proceed, show the install command and ask whether they want it at user level (`-g`) or in this project:

```bash
npx skills add <owner/repo@skill> [-g]
```

Run it only after they choose. Leave out `-y`, so the CLI's own confirmation still shows.

## Popular sources

Many skills come from `vercel-labs/agent-skills` or `ComposioHQ/awesome-claude-skills`.

## When No Skills Are Found

If no relevant skills exist:

1. Acknowledge that no existing skill was found
2. Offer to help with the task directly using your general capabilities
3. Suggest the user could create their own skill with `npx skills init`
