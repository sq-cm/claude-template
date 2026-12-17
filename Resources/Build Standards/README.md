# Resources/Build Standards

Authoritative technical standards for specialized roles. These files define how work is executed at the code level and are extracted from persona files for maintainability and clarity.

## Current Standards

| File                                                              | Role    | Purpose                                                                                    |
| ----------------------------------------------------------------- | ------- | ------------------------------------------------------------------------------------------ |
| [`code-minimalism-standard.md`](code-minimalism-standard.md)      | `vault-tooling`, `expo-mobile`, `email-build` and `webflow` skills | Decision ladder + guards for minimal code; enforced via the code-minimalism-review skill |
| [`frontend-design-defaults.md`](frontend-design-defaults.md)      | Jordan; `vault-tooling`, `webflow` and `prototype` skills | Fallback ban list for frontend/visual work with no style direction; brand and design system always win |

This folder is for standards shared by more than one persona or skill. A standard that belongs to one skill lives in that skill's folder, as the HTML email standard does: [`email-build-standards.md`](../../.claude/skills/email-build/email-build-standards.md).

## Ownership

Build standards are maintained by the assigned role and referenced from their persona file. Changes should be routed through @{Orchestrator}. A build standard is a rule file, so changing one is a risky job and gets Checkpoints A and B under the [Advisor Checkpoints SOP](../SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint.

## Adding a new standard

1. Extract the relevant section from the persona file (editing a persona file is a risky job, so it gets Checkpoints A and B)
2. Create a new `.md` file in this folder with a clear title and purpose statement
3. Update the persona to link to the new standard file
4. Add an entry to this README
