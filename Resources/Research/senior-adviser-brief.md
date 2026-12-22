# Research brief: Odin, Senior Adviser

Prepared by: helper for the Orchestrator
Date: 21/12/2026
Persona file: `.claude/agents/senior-adviser.md`
Locale: en-AU

Until today this file was a copy of the persona file, so Odin never had a real research basis. This brief gives him one. It describes the role as it stands, records how it got here, sets out what two pieces of outside research mean for him, and ends with a gap list against the persona file. It recommends changes and makes none.

External claims cite only the research pack the Orchestrator fetched on 21/12/2026. Claims the pack marks as search-level (abstract or listing only) are labelled **[search-level]**. Anything else is drawn from vault files, named inline.

---

## 1. The role as it stands

- **Roster.** Two personas remain: Odin (Senior Adviser) and Quinn (QA Compliance Reviewer). Specialist work runs in plain helpers that load a skill (`Resources/SOPs/Persona Template SOP.md`, Purpose line; `Vault/Memory/theme-name-map.md`).
- **Dispatch.** Only the Orchestrator calls Odin, through the registered `Senior Adviser` agent type, which carries the model pin. Sub-agents are depth-1: a helper that reaches a checkpoint returns a checkpoint request, and the Orchestrator dispatches Odin and routes the verdict back (`Vault/Rules/all-agents.md` § Sub-Agent Depth; Advisor Checkpoints SOP § Checkpoint-request contract).
- **When he runs.** A job gets at most two reviews. Not risky: none. Risky, not client work: Checkpoint A (plan) and Checkpoint B (finished work). Client work: Checkpoint A only if risky, then the QA Gate, with no Checkpoint B. Risky means a change to a rule file or guard, something that can't be taken back, or, for client work, a regulated claim or a foundation piece. Unsure means risky (Advisor Checkpoints SOP § When to run a checkpoint; `AGENTS.md` § Advisor Checkpoints).
- **What counts as a review.** Only A, B and the QA Gate. A reconcile call to Odin is part of the review it follows and never adds one.
- **Output.** At most 100 words, as numbered steps, naming the risk or missing constraint rather than a style preference, weighted to evidence in the transcript, and reconciling openly when the requester's evidence contradicts earlier advice. This is the cost-control lever (Advisor Checkpoints SOP § Response-shape rules).
- **Tools.** Read, Glob and Grep only. He checks claims against files but never writes, edits or produces deliverables.
- **Model.** Frontmatter pins `claude-fable-5-2` at `effort: high`, set by user ruling. The Gatekeeper tier and credit rules live in Persona Template SOP § Model assignment. Without Fable access, a clone sets a local choice: `model-choices.sh set SeniorAdviser claude-opus-5-6 xhigh` (README § Requirements).
- **When he's unavailable.** Retry once, then the Orchestrator self-reviews against three fixed questions and logs the miss. Config, credit and content-refusal failures are blockers with no self-review substitute (Odin Fallback SOP).

## 2. What changed since setup

From `git log -- .claude/agents/senior-adviser.md` and the Advisor Checkpoints SOP history. Commit hashes in brackets.

**Model and effort.** The pin moved often, mostly to follow model releases and Fable availability windows:

| Date | Change |
|---|---|
| 29/05/2026 | Roster on Opus 4.8 / Sonnet 4.6 (0f37b1e) |
| 10/06/2026 | Odin to Fable 5 (87e9207); back to `claude-opus-4-8` on 15/06 (91a5c51) |
| 02/07–25/07/2026 | Fable 5 window: pinned, reverted when it lapsed (29988e3), re-pinned (d7795d8, 7a01366), top tier migrated to Fable 5 (32ff836) |
| 07/08–13/08/2026 | Effort values set per tier; Gatekeeper effort medium to high (399ce22, 54d9ee6) |
| 02/09/2026 | Pin to `claude-fable-5-1` (53d3327) |
| 23/09/2026 | Roster to `claude-opus-5-5` (549c09f) |
| 14/10/2026 | Odin to `claude-opus-5-5` at `xhigh` (dd7ecb4) |
| 10/11/2026 | Both gatekeepers to `claude-fable-5-2`, Odin at `xhigh` (a3f9afd); model notes point at the `model:` pin, never a per-call `model` (e7c9ce3) |
| 12/11/2026 | Odin to `effort: high` (27fa03f), the current state |

**Governance.**

- 26/05/2026: depth-1 sub-agent architecture enforced (3ec83f6).
- 03/12/2026: checkpoint-request contract written into every persona and the template (7a8c061).
- 10/12/2026: sub-agents stop loading the Orchestrator's rules (c5fc336).
- 11/12–21/12/2026: specialist personas retired into skills in a run of PRs (#441 to #522), leaving Odin and Quinn.
- 17/12/2026: "at most two reviews per job", stated once in the Advisor Checkpoints SOP (510ba68). Client work lost Checkpoint B; the QA Gate replaces it.

What this means: Odin now reviews work done by helpers running skills, not by named specialists. His briefs come from the Orchestrator, who is also the author or dispatcher of most work he reviews.

## 3. Findings from the research

### 3.1 The native advisor tool is deprecated

- Claude Code's advisor tool is deprecated. It turns off on 5 January 2027 UTC for subscriptions and Console accounts, and on 20 January 2027 UTC for Claude Platform on AWS and Claude Models on Google Cloud. The page recommends "choosing a single strong model with /model instead" ([A1], read 21/12/2026).
- The native tool is model-driven: Claude decides when to consult it, and "the timing is model-driven rather than rule-based". The advisor "receives the full conversation, including every tool call and result" ([A1]).
- Pairing: "an advisor must rank at or above your session's main model". A Fable 5.2 main model accepts only a Fable 5.2 advisor. "Subagents inherit the configured advisor and apply the same pairing check against their own model" ([A1]).
- On a mismatched pairing, the pack's summary of the docs says the advisor is not attached and a refused pairing is resent without it, with no error shown ([A1]). The vault says the opposite: dispatch fails with `cannot be used as an advisor when the request model is '<model>'` (Advisor Checkpoints SOP line 15; Odin Fallback SOP line 16). One of the two is out of date. Neither was tested live for this brief.

**What it means for Odin.**

1. Odin does not depend on the native tool. He is a sub-agent with a pinned model, called at fixed points. The deprecation removes the thing he was "adapted from", not the thing he is. *Inferred:* the pack says nothing about sub-agents losing their pinned models, so the checkpoint mechanism should be unaffected.
2. After 5/1/2027 the `advisorModel` setting does nothing, so the pairing rule and the error it guards against stop applying. Until then a user who has set `advisorModel` still needs it at `claude-fable-5-2`, because sub-agents inherit it ([A1]).
3. Mentions of `advisorModel` in the persona file are therefore short-lived. The pairing rule belongs in one place (Advisor Checkpoints SOP), not repeated in the persona.
4. The native advisor saw the whole conversation. Odin sees only the brief. Two of the three entries in `odin-misses.md` came from context missing from that brief (§ 4), which is the main cost of the fixed-checkpoint design. The dispatch brief has to carry what the native advisor would have seen for free.
5. The model pin and effort need no change on this evidence. The docs' advice to pick "a single strong model" concerns the session model, not a sub-agent pin.

### 3.2 Self-preference and self-review bias

- Self-preference bias "persists even when evaluation criteria are entirely objective". Where the generator failed, a judge can be "more than 50% more likely to incorrectly mark them as satisfied" when the output is its own. Ensembling judges "helps mitigate SPB, but without fully eliminating it" (Pombal, Rei, Martins, arXiv 2604.06996, v3 03/08/2026 [A2]).
- With a deterministic verifier as ground truth, revision showed "no detectable self-preference" (−5.1 pp, 95% CI [−12.9, +2.7]); effects under about 13 pp can't be ruled out (Guey, Bougault, arXiv 2606.20093, 18/06/2026 [A2]). The pack's reading: self-preference shows up in judgement-based review more than in checks against a fixed verifier.
- **[search-level]** Label and authorship cues bias judges in both directions (arXiv 2608.18091). Sycophancy can outweigh identity effects and is reduced by anonymisation. Keeping production and review in separate sessions improves error-catching. Self-correction without ground truth can make reasoning worse. No 2026 paper was found that tests plan critique specifically ([A2]).

**What it means for Odin.**

1. **Reviewing his own file.** A change to `senior-adviser.md` is a persona-file change, so it is risky and gets Checkpoints A and B, and Odin is the reviewer. That is a reviewer judging rules about himself. Lean on checks with a fixed answer, such as `validate.sh`, a grep for leftover `advisorModel` strings, and the section order in Persona Template SOP, and treat Odin's judgement calls on his own role as one input rather than the verdict. *Inferred:* naming this in the Checkpoint A brief, and letting the user rule on any disputed point, is cheaper than adding a third review.
2. **Verifiable criteria beat judgement.** The 2026 evidence ([A2]) suggests bias is smallest where there is a fixed answer to check against. Checkpoint briefs should state checkable criteria where they exist (tests pass, files named, links resolve, settled decisions not reopened) so Odin's verdict rests on them. All three logged misses were checkable facts that Odin asserted wrongly or without checking (§ 4).
3. **Fresh session.** Odin already runs as a separate sub-agent with no shared transcript, so production and review are separated by design. **[search-level]** support for that separation ([A2]).
4. **Authorship cues.** **[search-level]** Anonymisation reduces sycophancy ([A2]). Checkpoint briefs need not say who wrote the work or how confident they are. *Unverified for plan review:* no paper tested it ([A2]).
5. **Self-review fallback.** When Odin is unavailable, the Orchestrator reviews work it often wrote or dispatched. The A2 evidence says that is the weakest form of review. The Fallback SOP's three questions are judgement prompts with no fixed answer. *Inferred:* adding one verifiable check to the fallback (run the validator, re-grep the claims) would help. This is a follow-up for that SOP, not this persona.
6. **Cross-checkpoint coherence.** The persona already says Odin does not self-review for coherence across checkpoints and the Orchestrator surfaces concerns to the user. The evidence on self-correction without ground truth **[search-level]** supports keeping that.

## 4. Lessons from `Vault/Memory/odin-misses.md`

Three entries, all from audits:

| Date | Miss | Kind |
|---|---|---|
| 15/05/2026 | Agreed a file was orphaned without grepping for inbound references; `README.md` embedded it | Unchecked fact |
| 17/07/2026 | Called a link dead after resolving it from the repo root instead of the citing file's folder | Wrong check |
| 04/08/2026 | Ruled to stub a file whose deletion had been rejected twice; the rejected list was not in his brief | Missing context |

Patterns:

1. Odin can check claims with Read, Glob and Grep, and two misses came from not checking or checking wrongly. A standing rule fits his Constraints: before asserting that a file is orphaned, a link is dead or a thing is absent, confirm with Glob or Grep, resolving paths from the citing file.
2. One miss came from context the brief didn't carry. Settled decisions (`Vault/Plans/README.md` considered-and-rejected sections, `context.md` standing rulings) belong in the dispatch brief. That is an Orchestrator duty in the Advisor Checkpoints SOP, not a persona rule.
3. No misses are logged since 04/08/2026. That may mean fewer misses or less logging. The log can't tell the two apart.
4. The Fallback SOP tells the Orchestrator to log fallbacks here under columns (`Date | Persona | Checkpoint | Reason | Self-review risk noted`) that this log doesn't use. This is already on the open to-do list; noted for completeness.

## 5. Gap list against the persona file

Each item: section, current text, problem, recommended change. Frontmatter `model:` and `effort:` stay as they are; nothing in this brief argues for changing them.

1. **Skills I Reach For.** Current: "TODO: see P2.3 — `advisor-checkpoint` (a formalised skill …)". Problem: stale. The idea is now tracked in `Vault/Plans/OPEN.md` ("Decide: build an `advisor-checkpoint` skill?"). Change: delete the line. This leaves two bullets; the template targets three and allows two plus a TODO only "when no honest third match exists". Either accept two bullets or name a third honest match. The open question in § 6 affects which.

2. **Invocation, model note.** Current: "> **Model note:** Odin runs on `claude-fable-5-2` at `effort: high` …" (about 150 words covering credits, `advisorModel`, the per-call rule, refusal handling and the way back with four `validate.sh` counts). Problem: it repeats Persona Template SOP § Model assignment, which says a persona's model note "is a readable pointer to this SOP, not the system of record". Repeats drift. Change: slim it to one line, e.g. "Model note: pin and effort are set in this file's frontmatter; tier, credits, refusal handling and the way back are in Persona Template SOP § Model assignment." Caveat: the four `validate.sh` counts for the way back are not in that SOP section. They are in `README.md` line 98. Point there as well, or move the counts into the SOP first (follow-up).

3. **Invocation, model note (`advisorModel`).** Current: "If the user-level `advisorModel` is set, it must be `claude-fable-5-2` (Advisor Checkpoints SOP § Advisor-model pairing)." Problem: duplicates the SOP and stops meaning anything after 05/01/2027 ([A1]). Change: removed with item 2. The SOP keeps the rule until the cut-off.

4. **Basis.** Current: "The native advisor server tool is also available in Claude Code, governed by the `advisorModel` setting (per the Claude Code docs, checked 12/11/2026; not tested live). It is off unless `advisorModel` is set …". Problem: present tense for a deprecated tool turning off on 05/01/2027 ([A1]), and the 12/11/2026 check is out of date. Change: one line of history, e.g. "Pattern adapted from Anthropic's advisor tool (deprecated; off from 05/01/2027 per the Claude Code docs, read 21/12/2026). Odin runs it as a pinned sub-agent at fixed checkpoints, which does not depend on that tool." Keep the SOP and brief pointers.

5. **Constraints & Guardrails.** Current: "**No execution**: Odin may read and search files (Read, Glob, Grep) to check a claim …". Problem: permission to check exists, but no duty to check before asserting. Two logged misses were unchecked or wrongly checked facts (§ 4). Change: add one bullet, e.g. "Before saying a file is orphaned, a link is dead or something is missing, confirm it with Glob or Grep, resolving paths from the citing file."

6. **Constraints & Guardrails (verifiable criteria).** Current: no mention. Problem: self-preference is weaker against fixed checks than in judgement ([A2]), and Odin reviews changes to his own file. Change: one bullet, e.g. "Where the brief gives a checkable criterion, rule on it first and say which findings are checked facts and which are judgement." Stays inside the 100-word shape.

7. **Advisor Checkpoints.** Current: "**Exempt — Odin IS the advisor.**" Problem: right, but silent on the case where the job changes Odin's own file. Change: one sentence noting that on changes to his own persona file his judgement calls go to the user for a ruling, with checkable points settled by the validator and grep. *Optional:* this could sit in the Advisor Checkpoints SOP instead, as it binds the Orchestrator more than Odin.

8. **Section order.** Current order: Identity, Personality Traits, Expertise Areas, Skills I Reach For, Invocation, Constraints & Guardrails, Team Relationships, Advisor Checkpoints, Basis. The template has Constraints, then "Workflow — Advisor Checkpoints", then Team Relationships, then Basis, and no Invocation section. Problem: minor drift. Invocation and the exempt checkpoint section are justified by Odin's role. Change: none needed. Optionally move "Advisor Checkpoints" above "Team Relationships" to match the template's order.

9. **Basis (brief pointer).** Current: "Research brief: `Resources/Research/senior-adviser-brief.md`." Problem: none now that the brief is real. Change: keep.

### Follow-up, out of scope (outside the persona file)

The advisor deprecation affects these. Listed for the Orchestrator; not changed here.

- **Advisor Checkpoints SOP** line 13 ("The native advisor server-tool ships in Claude Code …") and line 15 (§ Advisor-model pairing, "load-bearing"). Present tense; becomes void after 05/01/2027. The claimed error string conflicts with the docs' "no error shown" ([A1]).
- **Odin Fallback SOP** line 16, the "Not this fallback" note on the `cannot be used as an advisor …` error. Same conflict; same cut-off.
- **`README.md`** line 98: "If you set your user-level `advisorModel`, it must be `claude-fable-5-2` …".
- **Persona Template SOP § Model assignment**: holds no `validate.sh` counts for the way back, so item 2's pointer is incomplete until they move there or the pointer also names `README.md`. Separately, `README.md` says to change the counts for the way back while the Fallback SOP says to leave them alone for the temporary per-check edit. Both may be right for their cases, but the difference isn't explained.
- **Odin Fallback SOP** Step 2 and Step 4: add a verifiable check to the self-review (§ 3.2 point 5) and align the log columns with `odin-misses.md` (already open).
- `CHANGELOG.md` mentions `advisorModel` as history. Leave it.

## 6. Open questions and unconfirmed claims

- Which pairing behaviour is current: an error, as the vault says, or a silent resend without the advisor, as the pack says ([A1])? Not tested live. It only matters until 05/01/2027.
- Whether sub-agent model pins are affected in any way by the deprecation. *Inferred* not, as [A1] covers only the advisor tool.
- No 2026 paper tests self-preference in plan critique ([A2], search-level). Applying the A2 findings to Checkpoint A is an extrapolation.
- Cross-model review (Fable 5.2 reviewing work from another model) may reduce self-preference. The pack doesn't test this; unverified.
- Odin's tools are Read, Glob and Grep, with no Skill tool. "Skills I Reach For" therefore means skills whose standards he applies by reading them, not skills he loads. Worth a decision when item 1 is settled.
- Whether the quiet `odin-misses.md` since 04/08/2026 reflects fewer misses or less logging.

## 7. Sources

External (from the Orchestrator's research pack, fetched 21/12/2026):

- **[A1]** Claude Code docs, "Advisor tool", https://code.claude.com/docs/en/advisor.md (read 21/12/2026; page shows no date). Supported: deprecation and cut-off dates, how the native advisor works, pairing, sub-agent inheritance, mismatch behaviour, cost.
- **[A2]** Pombal, Rei, Martins, "Self-Preference Bias in Rubric-Based Evaluation of Large Language Models", arXiv 2604.06996 (v1 08/04/2026, v3 03/08/2026), https://arxiv.org/abs/2604.06996. Supported: self-preference persists under objective criteria; ensembling helps partly.
- **[A2]** Guey, Bougault, "Self-Preference Is Weak or Absent in Verifiable Instruction-Following Revision", arXiv 2606.20093 (18/06/2026), https://arxiv.org/abs/2606.20093. Supported: little or no self-preference against a deterministic verifier.
- **[A2, search-level]** arXiv 2608.18091 and unnamed search results on sycophancy, anonymisation, separate review sessions and self-correction (abstracts not read in full).

Vault (read 21/12/2026): `.claude/agents/senior-adviser.md`; `Resources/SOPs/Advisor Checkpoints SOP.md`; `Resources/SOPs/Odin Fallback SOP.md`; `Resources/SOPs/Persona Template SOP.md`; `AGENTS.md` § Advisor Checkpoints; `Vault/Rules/all-agents.md`; `Vault/Memory/odin-misses.md`; `Vault/Memory/theme-name-map.md`; `Vault/Plans/OPEN.md`; `README.md` line 98; git history of the persona file and the Advisor Checkpoints SOP.
