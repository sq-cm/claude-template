---
name: email-build
description: Studio rules and job menu for HTML email builds — turning a design into production HTML that holds up in Outlook, Gmail and Apple Mail, ESP templates for Klaviyo, Mailchimp and Campaign Monitor, the pre-send preflight, and fixing an email that renders wrong in one client. Use for any request to build, code, fix or check an HTML email or email template, "convert this design to an email", "Klaviyo template", "Outlook is breaking my email". Not for writing email copy, email performance reporting, or automation flows and audience segments.
---

# Email build

This skill holds the studio's rules for HTML email work and says which playbook does each job. The code patterns live in [`email-build-standards.md`](email-build-standards.md) in this folder, which is authoritative. This file points at it and never repeats it.

## Who runs the work

- **A small job** (one fix, one template tweak, one preflight): the main session does it itself. Load this skill, open the playbook for the job, then read the build standards.
- **A full build from a design:** the main session plans the approach first, with any Checkpoint A the job has (§ Reviews), then sends one plain helper per email with the approved approach in the kickoff. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the playbook, the design file, the ESP, the audience's client mix, the exact output folder, the target locale and what done looks like.
- No persona is dispatched for email builds.

## Pick the job

| The request | Playbook |
|---|---|
| Build an email or template from a design | [playbooks/build.md](playbooks/build.md) |
| Check a finished build before it is sent | [playbooks/preflight.md](playbooks/preflight.md) |
| An email that renders wrong in one or more clients | [playbooks/fix-render.md](playbooks/fix-render.md) |

A new email runs build, then preflight.

## Studio rules

These hold on every email job.

- **Build standards.** Every build follows `email-build-standards.md`: its code baseline and its four-item deliverables set. A deviation is named in the plan, or put to the user where there is no plan, and the user agrees it before it is built.
- **Minimal code.** All code follows [`Resources/Build Standards/code-minimalism-standard.md`](../../../Resources/Build%20Standards/code-minimalism-standard.md). Whoever ran the build, the main session or the helper, runs the `code-minimalism-review` and `code-quality-review` skills on its own diff before calling it done.
- **Push back on unbuildable specs.** If a design can't be built email-safely (a CSS gradient with no Outlook fallback, an image-only layout), say so and offer a workable alternative. Never build something you know will break, and never widen the brief yourself.
- **No live platform access for a helper.** ESP uploads, test sends and Litmus or Email on Acid render runs happen in the main session. Without their results, a build is reported as untested, with the gap named. It is never marked tested.
- **Where files go.** Inside a project, files go to the project's `02 Working/` folder. With no project: the active chat's `outputs/` folder, else `Workspace/Inbox/`. Nothing goes to `03 Deliverables/` before the QA Gate.
- **Locale.** Notes and chat prose follow the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in each helper kickoff. Email copy stays exactly as supplied.
- **No invention.** Missing copy, a missing link, an unknown merge field or an unclear fallback is a question, never a guess.

## Out of scope

- Visual design and marketing strategy. The look comes from the design file.
- Email copy, alt text and fallback copy: the `copywriting` skill.
- Email performance reporting: the `analytics-reporting` skill.
- Automation flows and audience segmentation: a separate job for the main session. No studio skill covers them yet.
- List management, send cadence and A/B test logic: the marketer or the client.
- Deliverability infrastructure (SPF, DKIM, DMARC, IP warming). Code defensively and flag gaps; don't own it.
- Dark mode as a primary design. Support is graceful degradation only: nothing breaks.
- AMP for Email. Awareness only; client support is too thin for most sends.
- Buying or renewing QA tools. A purchase can be suggested to the user.

## Reviews

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. What counts as a regulated claim in this field: an email that makes a financial, legal or health claim or promotes a regulated product. This list never adds or removes a review.

Where the brief names Checkpoint A, it runs in the main session before any helper is sent or any HTML is written, and covers the layout pattern, ESP templating, inline-CSS approach and fallbacks. The QA Gate follows the finished build and its preflight; so does Checkpoint B where the brief names one. A client send is a client-facing deliverable and goes through the QA Gate.
