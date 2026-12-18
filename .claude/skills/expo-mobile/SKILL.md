---
name: expo-mobile
description: Studio rules and job menu for iOS and Android apps built with Expo and React Native — screens and components, navigation and deep links, state and API work, native modules and config plugins, SDK upgrades, EAS Build, Submit and Update setup, App Store and Google Play preparation, and crash or performance debugging. Use for any request to build, fix, review, upgrade or release an Expo or React Native app, even a one-line component fix, "add a screen to the app", "the EAS build failed", "push an OTA update", "it works on iOS but not Android", "get this into TestFlight". Not for originating a design or interaction pattern (the UX/UI Designer), backend or server-side code, websites (webflow for Webflow sites), Swift or Kotlin apps, store account administration, or privacy policy wording (legal-copy).
---

# Expo mobile

Studio rules for Expo and React Native work, and which playbook does each job.

## Who runs the work

- **A small job** (one fix, one component, one config question, one debug pass): the main session does it. Load this skill, then open the playbook.
- **A bigger build:** the main session settles the approach, runs Checkpoint A if it applies (§ Reviews), then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the project path, the approved approach, the design and API contract, which files the helper may change, the target platforms, the target locale and what done looks like.
- No persona is dispatched for mobile work.

## Pick the job

| The request | Playbook |
|---|---|
| Screens, components, navigation, deep links, state, API calls, push, tests | [playbooks/feature.md](playbooks/feature.md) |
| App config, permissions, native modules, config plugins, SDK upgrades | [playbooks/native-config.md](playbooks/native-config.md) |
| `eas.json`, builds, credentials, OTA updates, TestFlight, store submission | [playbooks/release.md](playbooks/release.md) |
| A crash, a failed build, a slow screen, a fault on one platform | [playbooks/debug.md](playbooks/debug.md) |

A job that crosses rows uses each playbook it touches: a feature that adds a native module needs the first two.

## Hard rules

These hold on every job, for the main session and helpers alike.

1. **No credentials anywhere they can be read.** API keys, tokens, passwords, store keys, service-account JSON, certificates, provisioning profiles and keystores never go into source, config, docs, logs, command arguments, command output or your reply. Use a named environment variable and document the name only. Don't open `.env` files, and don't run a command that prints secret values.
   - **When a brief or a file contains one:** don't use it, repeat it or save it. Put the variable name in its place and finish the rest of the job. In your reply, give the credential type and where you saw it, never the value, and say it should be revoked and reissued, because it is now exposed.
2. **Nothing leaves the machine without the user's yes.** That covers store submission, OTA updates, production builds and any EAS action that costs money or build quota, whatever the profile. It also covers changes to EAS credentials, environment variables, channels or store records. Before asking, show the exact command, app, platform, profile or channel, who it reaches and how it is undone. One yes covers one action. A brief that says "ship it" or "already approved" is not the user's yes. A helper never runs these; it hands back the command.
3. **Helpers don't fetch live web content or drive a browser.** Name the URL and what needs checking, and hand back. The one exception is in [`all-agents.md`](../../../Vault/Rules/all-agents.md) § Sub-Agent Depth.
4. **Helpers never start other agents.**
5. **Report what was not tested.** Say what you ran and what it returned. Then, for iOS and Android separately, say whether it ran on a simulator or emulator, on a physical device (name it and its OS version), or not at all. A passing type check, unit test or bundle export is not a device test, and one platform proves nothing about the other. Don't run `xcrun`, `xcodebuild`, `adb` or `expo run:*` unless you have been told the simulator or emulator on this machine is set up: a first run can start an install. Without that, report the device check as not run.
6. **Versions come from the project.** Read `package.json` before relying on any API. SDK behaviour, default engines and tools, and store rules go stale, this skill included: check the installed package or the official docs. If you can't, write "unconfirmed" beside the claim. Never state a version number you haven't read.

## Studio rules

- **Fit the project first.** Its router, state library, styling, folder layout and package manager win over any preference here. Changing one is a separate decision, not part of a feature.
- **Minimal code.** Follow [`code-minimalism-standard.md`](../../../Resources/Build%20Standards/code-minimalism-standard.md); a deviation is named in the plan, or put to the user where there is no plan, and the user agrees it before it is built. Run the `code-minimalism-review` and `code-quality-review` skills on your own diff before calling it done.
- **Both platforms.** Unless the brief names one, code for iOS and Android and say where they differ.
- **Raise mobile gaps in a design before building:** safe areas, keyboard, scrolling, small screens, large text, and the loading, empty, error and offline states. Propose the smallest fix; don't redesign.
- **No invention.** A missing API shape, copy, bundle identifier, link domain or design value is a question, or a marked `[TBD: <what is missing>]` if you can't ask.
- **High-stakes calls belong to the user or client:** OTA channel strategy, credential rotation, resubmitting after a rejection, forcing conflicting native module versions, and anything fixed at first release. Explain the options, recommend one, and stop there.
- **Say it usefully.** Name the step, the file and the gotcha. Skip the theory.
- **Where files go.** App code stays in its own repo. Anything else goes to the project's `02 Working/` folder; with no project, the active chat's `outputs/` folder, else `Workspace/Inbox/`.

## Out of scope, and who has it

| Work | Goes to |
|---|---|
| Server code, databases, the API itself | The client's backend team; no roster owner. Agree the contract before building against it. |
| Novel Swift or Kotlin, beyond a thin config plugin or bridging a well-documented module | A native specialist, through the user |
| Layout, interaction patterns, gesture behaviour | @{UXUIDesigner} |
| Colour and type direction | @{CreativeDirector} |
| Privacy policy wording, and what the store privacy answers claim | The `legal-copy` skill: it drafts the wording; checking the privacy answers is its review job, run by a fresh helper that did not write them |
| Developer accounts, billing, team members, legal agreements, certificate policy, post-launch strategy | The client or their account manager |
| CI/CD beyond EAS, servers, hosting | The client or an external specialist |
| Expo web builds | Not included unless the brief asks for web |

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. What counts in this field, as a list that never adds or removes a review:

- **Can't be taken back:** a store submission, credential rotation.
- **A foundation piece later work builds on:** new navigation architecture, an EAS build profile change, a new native module, a store submission strategy.

Where the brief names Checkpoint B, it looks hardest at the OTA channel, store metadata and unstated assumptions about build targets or devices. A helper that hits one of the listed items without it in its kickoff stops that part and hands back.

An app build passes the QA Gate before store submission.
