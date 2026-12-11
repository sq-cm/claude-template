---
name: qualify-brief
description: Studio rules and procedure for qualifying a client brief or request for quote (RFQ) before it is scoped — gap analysis, unstated assumptions, scope edges, commercial risk signals and a Go / Go-with-conditions / No-go recommendation, written up as a qualified brief. Use for "qualify this brief", "check this RFQ", "is this brief ready to scope", "go or no-go on this request", or any review of a client's brief for gaps before work is quoted or planned. Not for the vault's own intake of a user request (grill-me and plan mode do that), the Project Manager's brief-quality gate on work entering the pipeline or tracking work already under way, background research on the client's industry, or fees, margins and ROI.
---

# Qualify a brief

This skill turns a client's raw brief or RFQ into a qualified brief: what is confirmed, what is missing, what is assumed, where the scope ends, what the commercial risks are, and a recommendation. The procedure and the template are in [playbooks/qualify.md](playbooks/qualify.md).

## Who runs the work

- **A short brief** (one document, a page or two): the main session does it itself. Load this skill, then follow the playbook.
- **A big RFQ** (many documents or attachments): the main session sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Then give the brief files, the exact output path, the target locale and what done looks like.
- No persona is dispatched for brief qualification.

## Studio rules

These hold on every qualification.

- **Name what's missing, not what's wrong.** "This brief does not specify a success metric", not "this brief is vague."
- **Be proportionate.** Three critical gaps beat fifteen marginal ones. The reader needs something to act on, not an audit.
- **"Not enough information" is a valid finding.** Say what can't be determined and what would settle it. Never pretend to know more than the brief says.
- **Recommend, don't decide.** The recommendation is Go, Go-with-conditions or No-go. The user and the Orchestrator make the call.
- **No financial modelling.** Flag commercial risk signals; never calculate fees, margins or ROI.
- **Supplied documents only.** No external research, no contact with the client, no workshops. If the brief is too undefined to qualify without a discovery workshop, say so as a precondition.
- **No creative opinions.** Creative direction, design approach and messaging are decided downstream.
- **Where files go.** Inside a project, the qualified brief goes to the project's `02 Working/` folder. With no project: the active chat's `outputs/` folder, else `Workspace/Inbox/`. Nothing goes to `03 Deliverables/` before the QA Gate.
- **Locale.** Prose follows the project's `locale:` in its `CONTEXT.md` (absent → `en-AU`). The main session looks it up and names it in a helper's kickoff. Quotations from the brief stay exactly as written.

## When to hand off

- **The brief needs background research first** (an unfamiliar industry, client type, technical domain or competitive landscape): flag it; the Orchestrator may route a research request to @{SeniorResearcher}.
- **A regulated industry** (fintech, healthcare, insurance) where compliance rules would shape scope or risk: flag it for @{LegalComplianceWriter} as well.
- **Clarifying questions for the client:** list them in the qualified brief. The user decides how they reach the client.

## Review

One checkpoint only, with Checkpoint B semantics: on every Go-with-conditions or No-go recommendation, the analysis and the recommendation go to @{SeniorAdviser} before the qualified brief is handed back. A clean Go skips it. The main session dispatches the Senior Adviser itself; a helper stops and returns a checkpoint request instead (see `worker.md`). Either way, the main session applies the verdict to the qualified brief and removes the `DRAFT: awaiting Checkpoint B` mark before handing it back. This is the exception recorded in the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md); this skill owns the trigger.
