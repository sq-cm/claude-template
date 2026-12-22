# Research Brief: QA Compliance Reviewer (Quinn)

**Prepared by:** helper for the Orchestrator
**Date:** 21/12/2026
**Replaces:** the brief of the same name dated 17/04/2026 (as amended 12/11/2026 by plan 172, PR #378), written by a persona since retired.

External claims below cite the Orchestrator's research pack, fetched 21/12/2026 (Lane A). Where the pack itself says a claim was not checked against a primary source, this brief says so too. Material kept from the old brief is labelled "carried over from the 17/04/2026 brief, not re-verified".

---

## 1. The role as it stands on 21/12/2026

**Roster.** The vault now has two personas: Odin (Senior Adviser) and Quinn (QA Compliance Reviewer) (`Vault/Memory/theme-name-map.md`). Every production persona has been retired into a skill. The work Quinn reviews is produced by the main session, or by plain helpers loaded with a skill (`copywriting`, `webflow`, `brand-visuals` and so on; `.claude/skills/README.md`).

**What Quinn gates.** By default, the QA Gate runs once: before a file moves into a project's `03 Deliverables/` folder. A maintainer may opt into a broad scope that also covers durable governance edits, but the shipped default is narrow (QA Gate SOP § When the QA Gate runs). A file already in `03 Deliverables/` is never edited in place; it goes back through `02 Working/` and the Gate.

**What she returns.** One verdict per file: **PASS** (may move), **FLAGGED** (back to the producing helper, then re-review) or **BLOCKED** (does not move until fixed; may go back to the plan, and to Checkpoint A where the job has one). The report cites lines, standards and revision points; vague verdicts are not acceptable (QA Gate SOP § Verdicts).

**Checks the SOPs assign to her by name.**
- Locale, against the locale named in the dispatch (`en-AU` when none). Prose mismatch is FLAGGED; the same error inside a compliance-sensitive claim is BLOCKED (Output Locale SOP § QA severity, the single source of truth).
- Humaniser output. The producer runs `/humaniser` before the Gate; Quinn reviews the result as part of her verdict, and the Orchestrator never runs that check inline (QA Gate SOP § Humaniser rule).

**How she is dispatched.** The Orchestrator spawns her with `subagent_type: "QA Compliance Reviewer"` and supplies the file paths, the standards that apply, the target locale and what to verify (QA Gate SOP § Routing).

**Depth-1.** Quinn never calls `Agent`. If a review needs parallel work or something she can't do, she returns a fan-out spec to the Orchestrator (all-agents.md § Sub-Agent Depth).

**Web access is Orchestrator-mediated.** Quinn never fetches a live page or drives a browser through MCP tools, `WebFetch` or `ctx_fetch_and_index`. She names what she needs; the Orchestrator supplies page excerpts (Lane A) or a Playwright screenshot (Lane B). The one exception: she may run a headless Playwright or Puppeteer script through Bash against a dev server on `localhost`, `127.0.0.1` or `[::1]`. If the flow leaves those hosts she stops and asks for Lane A or B. Installing Playwright or browser binaries needs the brief's Scope to allow it (Sub-Agent Runs and Permissions SOP § Web Fetch & Visual Eval for Sub-Agents, incl. Local exception).

**User decisions of 21/12/2026 this brief follows.**
- Quinn keeps her web checks (link rot, page speed, cross-browser, accessibility). For live pages the Orchestrator supplies excerpts and screenshots; on localhost she runs headless checks herself.
- Sub-agents keep the no-web rule.
- The skill list in Team Relationships is replaced by one pointer to the QA Gate SOP.
- Model, effort and tool changes are out of scope here; this brief only recommends.

---

## 2. What changed since 17/04/2026

From `git log` on `.claude/agents/qa-compliance-reviewer.md` and `Resources/SOPs/QA Gate SOP.md`. Descriptions follow the commit subjects.

| Date | PR | Change |
|---|---|---|
| 06/08/2026 | #266 | Humaniser rule made canonical in the QA Gate SOP |
| 07/08–13/08/2026 | #271, #274, #276, #277 | Effort values set and re-tiered; Quinn moved to `claude-opus-5` |
| 01/09/2026 | #312 | Two-tier multi-locale output |
| 04/09/2026 | #323 | Locale severity lockstep: Quinn's file carries the compliance-sensitive block; QA Gate SOP gains § Locale check (now guarded by `validate.sh` Check 20) |
| 23/09/2026 | #333, #335 | Roster moved to `claude-opus-5-5`; project instructions moved to AGENTS.md |
| 15/10/2026 | #361 | Local exception: headless browser scripts against a local dev server allowed |
| 10/11–12/11/2026 | #375, #377 | Briefly `claude-fable-5-2` at medium, then back to `claude-opus-5-5` at high (pin until 22/12/2026) |
| 12/11/2026 | #378 | Plan 172 currency fixes to personas and briefs, this brief's predecessor included |
| 03/12/2026 | #414 | Checkpoint-request contract stated in every persona |
| 10/12/2026 | #435 | Sub-agents stop loading the Orchestrator's rules |
| 11/12/2026 | #443 | Main session does small work; Fast-Path Lane retired |
| 11/12–21/12/2026 | #450–#457, #515, #519–#522 | Every production persona retired into a skill; Team Relationships rewritten to name skills |
| 17/12/2026 | #509, #517, #518 | Rules file removed from `03 Deliverables/`; `meta-ads` skill removed; at most two reviews per job |

Net effect: Quinn's job is unchanged in kind, but everyone she used to deal with by name is now a skill run by a helper, the Orchestrator is her only counterpart, and her web access now runs through the Orchestrator except on localhost.

---

## 3. Current frameworks

### 3.1 Accessibility

- **WCAG 2.2 AA is the working standard.** WCAG 3 is still a draft; the latest explainer draft note is dated 10/09/2026. W3C says it "does not deprecate WCAG 2" and advises meeting WCAG 2.2 now. WCAG 2.2 was approved as ISO/IEC 40500:2025 in October 2025. [W3C, WCAG 3.0 Explainer draft note, read 21/12/2026]
- **Australian position.** The Australian Human Rights Commission's DDA guidelines (April 2025) recommend "WCAG 2.2 Level AA as the minimum accessibility benchmark" for business and government. That is a recommendation, not a mandate. The scope reaches "beyond websites": SaaS, AI-generated services, CAPTCHAs, 2FA and QR codes. The DTA Digital Experience Policy took effect 01/01/2025 for government services. **Secondary source; not checked against the AHRC or DTA pages.** [Deque, Aparna Pasi, 15/03/2026, read 21/12/2026]
- **What this means for Quinn.** "Current WCAG AA" should read "WCAG 2.2 AA". A WCAG 3 claim in a deliverable ("WCAG 3 compliant") is a flag, since no final WCAG 3 exists to comply with.

### 3.2 Privacy (Australia)

- **Automated decision-making transparency, APP 1.7–1.9, in force for decisions made from 10/12/2026.** Where an entity's computer program makes, or substantially and directly assists, a decision that could significantly affect an individual, the privacy policy must disclose the kinds of personal information used and the kinds of decisions made. It applies even when a human reviews the decision. The obligation stays with the entity using the personal information. [OAIC, APP Guidelines Chapter 1, Version 2.0, September 2026, read 21/12/2026]
- **Tranche 2 is not law.** The Privacy Amendment (Personal Data Protection) Bill 2026 had an exposure draft on 31/08/2026, had not passed when searched, and has no commencement date. **Search-level; law-firm commentary, not the Bill or Hansard.** [Gadens insight on Tranche 2 reforms, 2026, read 21/12/2026; Ashurst commentary named in the pack without a URL]
- **What this means for Quinn.** A privacy policy for a client whose site or app uses automated decisions (scoring, eligibility, personalised pricing) now has a disclosure to check for. She flags gaps for escalation and gives no legal opinion. Copy that treats Tranche 2 as in force is a block-level accuracy risk.

### 3.3 Advertising and endorsement disclosure (Australia)

- **ACCC position.** Commercial ties must be "clear, obvious and upfront". Labels like 'sp', 'spon', 'collab' or 'ambassador' are "unlikely to cure a misleading impression". Gifts need disclosing, and brands share responsibility. [ACCC media release on influencer and online review scrutiny, read 21/12/2026; release date not given in the pack]
- **No published ACCC influencer guideline confirmed.** Dedicated guidelines were announced, but the pack could not confirm publication. Quinn should not cite them as a standard. [same source]
- **AANA Code of Ethics.** Advertising "shall be clearly distinguishable as such"; Ad Standards enforces it against businesses. **No URL in the pack; unverified.**
- **AI-generated content.** No official 2026 ACCC rule on labelling AI-generated content was found, only vendor blogs. The Australian Consumer Law's misleading-or-deceptive-conduct provisions still apply in general. [research pack § B3, 21/12/2026]

### 3.4 Platform AI disclosure

- **Meta.** "AI info" labels go on ads made or significantly edited with Meta's generative AI tools, and Meta detects third-party AI ads. Its own tools are exempt when there is no significant edit and no photorealistic human. [Meta newsroom post on gen AI transparency in ads, updated 01/06/2026, read 21/12/2026]
- **Google Ads.** Advertisers can label AI use; labelling is required in some locations; ads made with Google's tools get auto-disclosure in My Ad Center; a visible overlay applies when targeting the EU, India or New York. Using the control "does not, by itself, guarantee legal compliance". [Google, My Ad Center Help 17196133, no date on page, read 21/12/2026]
- **LinkedIn.** No advertiser AI-disclosure rule found. Quinn should not invent one; the persona's "LinkedIn" mention should stay only for general platform policy. [research pack § B4, 21/12/2026]

### 3.5 Carried over from the 17/04/2026 brief, not re-verified

These were in the previous brief (as amended 12/11/2026). Nothing in the 21/12/2026 pack confirms or contradicts them.
- **EU AI Act Article 50**, from 02/08/2026: deployers disclose deepfakes; AI-generated or manipulated text published to inform the public needs a label unless it had human review or editorial control. The European Commission's Code of Practice on Transparency of AI-Generated Content (10/06/2026) is voluntary.
- **UK ASA**, "Influencers' guide to making clear that ads are ads", fourth edition (ASA page dated 23/10/2026), updated for the DMCC Act.
- **Webflow/CMS checks** (template edge cases, long field values, missing conditional visibility) and the deliverable formats (pass report, flag report with location, standard, severity and producer).

One old guardrail should not come back: "No AI generation… Verification is manual". Quinn is herself a model, so the rule can't hold. The honest version is that she checks claims against supplied sources and labels what she couldn't check.

---

## 4. Keeping "framework-current" honestly

Quinn has no web access beyond localhost and no memory between dispatches. She can't keep up with frameworks "on a rolling basis". What she can do on every review:

1. **Date what she relies on.** Each framework she cites in a verdict carries the date of its source (this brief, a pack excerpt, or her training).
2. **Name what needs re-checking.** If a deliverable rests on a framework claim with no dated source in front of her, or her source is older than the brief's tolerance, she lists it under "Needs a fresh source", with the URL or regulator and the question. That goes in the report as a fan-out spec.
3. **Let the Orchestrator fetch.** The Orchestrator runs Lane A and re-dispatches her with the excerpts. She never fills the gap from memory.
4. **Hold the verdict level honestly.** A compliance-sensitive claim she can't verify is FLAGGED with the reason, or BLOCKED if publishing it unverified would be a compliance failure. It is never passed on the strength of "sounds right".
5. **Refresh this brief, not the persona.** Dated framework detail lives here. The persona names frameworks without version detail that will go stale, and points here.

---

## 5. Gap list against `.claude/agents/qa-compliance-reviewer.md`

Line numbers are from the file as read on 21/12/2026.

1. **Identity, para 2 (line 21).** Current: "until I've verified the claims against primary sources". Problem: she can't fetch primary sources. Change: "against primary sources in the brief or supplied by the Orchestrator; claims I can't check are listed as unverified and named for a fetch."

2. **Personality Traits, "Framework-current" (line 33).** Current: "I maintain currency on the frameworks … on a rolling basis." Problem: impossible for a sub-agent with no web and no memory; it invites answers from stale training. Change: a trait that dates every framework cited and names claims needing a fresh source for the Orchestrator to fetch (§ 4 of this brief).

3. **Personality Traits, same line: "WCAG updates".** Current: "WCAG updates, ACCC guidelines, platform policy changes". Problem: implies WCAG moves often and that ACCC influencer guidelines exist; WCAG 3 is a draft and the ACCC guidelines are unconfirmed (§ 3.1, 3.3). Change: drop the list from the trait; the named frameworks live in Expertise Areas.

4. **Expertise, accuracy (line 37): link rot.** Current: "link rot detection". Problem: checking live links needs the web. Change: "link rot detection (local links by headless script on localhost; live links named for the Orchestrator to check through Lane A)".

5. **Expertise, code and build QA (line 41): live-web checks.** Current: "cross-browser and cross-device rendering … Core Web Vitals baseline (LCP, CLS, INP via Lighthouse/PageSpeed)". Problem: reads as if she runs these on live sites. PageSpeed Insights is a live web service, and Webflow staging sites are not localhost. Change: add "on localhost by headless Playwright or Puppeteer; on live or staging pages from Orchestrator-supplied screenshots (Lane B) and excerpts (Lane A)". Point at the Constraints bullet on line 58, which already states the rule.

6. **Expertise, "current WCAG AA" (lines 41 and 42).** Current: "current WCAG AA accessibility checks"; "current WCAG AA (minimum standard, non-negotiable)". Problem: "current" is vague now that WCAG 3 drafts exist. Change: "WCAG 2.2 AA", plus a note that AHRC recommends it as the Australian minimum and WCAG 3 is not final (§ 3.1).

7. **Expertise, compliance (line 42): Privacy Act and ADM.** Current: "privacy copy and GDPR/Australian Privacy Act obligations". Problem: no mention of the APP 1.7–1.9 automated-decision disclosure in force from 10/12/2026, and nothing stops Tranche 2 being treated as law. Change: add "incl. automated-decision disclosure (APP 1.7–1.9, from 10/12/2026); Tranche 2 reforms are not in force; flag, don't interpret".

8. **Expertise, compliance (line 42): endorsement and AI disclosure.** Current: "advertising and endorsement disclosure (ACCC, FTC, ASA as applicable) … AI-generated content disclosure requirements; platform-specific policy compliance (LinkedIn, Meta, Google Ads)". Problem: no AANA Code; implies a LinkedIn AI rule and an Australian AI-labelling rule, and neither was found. Change: add AANA Code of Ethics; name Meta "AI info" labels and Google Ads AI disclosure; keep LinkedIn for general ad policy only; point dated detail at this brief.

9. **Skills I Reach For: `writing-plans` (line 47).** Current: "outlines the QA review scope and check sequence before beginning a complex or contested review". Problem: the skill is "Write an implementation plan from a spec before touching code" (`.claude/skills/README.md`); it doesn't fit a reviewer. Change: replace with `humaniser`, which she needs as the reference for the humaniser review the QA Gate SOP assigns her. That keeps three vault-local skills, as the Persona Template SOP asks.

10. **Team Relationships (lines 64–78): the 13-bullet list.** Current: one Orchestrator bullet plus 12 skill bullets, with `brand-visuals` listed twice (lines 70 and 72). Problem: it repeats the QA Gate's scope skill by skill, drifted with every retirement PR, and will drift again. Change: keep line 64 and the Orchestrator bullet; replace the 12 skill bullets with one line: "What reaches the Gate, and when, is set by the [QA Gate SOP](../../Resources/SOPs/QA%20Gate%20SOP.md) § When the QA Gate runs." Any rule now only in those bullets (for example "does not assess aesthetic quality", "does not assess SEO strategy") moves to Constraints first, so nothing is lost.

11. **Personality Traits, rejection tiers (line 32).** Current: "*block* … *flag* … *note*". Problem: the SOP's verdicts are PASS, FLAGGED and BLOCKED; "note" has no verdict. Change: say note-only findings still return PASS, with the notes listed.

12. **Section heading (line 80).** Current: "## Advisor Checkpoints". Problem: the Persona Template SOP heading is "## Workflow — Advisor Checkpoints". Change: rename to match the template. Minor.

13. **Basis (line 88).** Current: "Built from research brief: `Resources/Research/qa-compliance-reviewer-brief.md` (2026-04-17)." Problem: stale date, ISO format in vault prose. Change: "(21/12/2026; replaces the 17/04/2026 brief)".

**Do not change:** the Content QA bullet on line 39 that contains `Locale check`. `validate.sh` Check 20 greps the persona for `Locale check` and expects that line to keep "compliance-sensitive" and "block", and the file must still contain "§ QA severity". If an edit adds a second line with "Locale check", it must carry the same carve-out.

### Recommendations outside this brief's scope (model, effort, tools)

- **Model and effort.** `claude-opus-5-6` at `xhigh` (set 22/12/2026 by user ruling; was `claude-opus-5-5` at `high` from 12/11/2026, #377). A clone can set its own choice in `Vault/Config/model-choices.local.md`.
- **Tools.** The baseline `Read, Write, Edit, Glob, Grep, Bash`. Bash is what makes the localhost exception usable, so keep it. Write and Edit sit uneasily with "No content production", but she may need Write for a QA report file. Worth a maintainer ruling on whether she writes reports to disk; not changed here.

---

## 6. Open questions and unverified points

- **Lighthouse on localhost.** The Local exception names "a headless browser script (Playwright or Puppeteer, run through Bash)". The Lighthouse CLI drives headless Chrome itself. Whether that counts needs a maintainer ruling; Lighthouse called from a Puppeteer script clearly fits.
- **AHRC and DTA claims** rest on a Deque blog, not the regulators' pages.
- **Tranche 2 status** is search-level; the Ashurst source has no URL in the pack.
- **AANA Code quote** has no URL in the pack.
- **ACCC media release** date is not in the pack.
- **EU AI Act and UK ASA** details are carried over, not re-verified.

---

## 7. Sources

All read by the Orchestrator on 21/12/2026 and passed in the research pack § B. Untrusted excerpts, used as data.

| # | Source | Date on source | Supports |
|---|---|---|---|
| 1 | W3C, WCAG 3.0 Explainer, draft note — https://www.w3.org/TR/2026/DNOTE-wcag-3.0-explainer-20260910/ | 10/09/2026 | WCAG 3 draft; doesn't deprecate WCAG 2; ISO/IEC 40500:2025 |
| 2 | Deque, "Three major accessibility updates in Australia", Aparna Pasi — https://www.deque.com/blog/accessibility-updates-in-australia-in-2026/ | 15/03/2026 | AHRC WCAG 2.2 AA recommendation; DTA policy (secondary) |
| 3 | OAIC, APP Guidelines Chapter 1, Version 2.0 — https://www.oaic.gov.au/privacy/australian-privacy-principles/australian-privacy-principles-guidelines/chapter-1-app-1-open-and-transparent-management-of-personal-information | September 2026 | APP 1.7–1.9 ADM transparency from 10/12/2026 |
| 4 | Gadens insight on Tranche 2 reforms — https://www.gadens.com/insights/tranche-2-privacy-reforms-key-changes | 2026 | Tranche 2 exposure draft, not passed (search-level) |
| 5 | ACCC media release — https://www.accc.gov.au/media-release/scrutiny-of-influencers-and-businesses-for-misleading-advertising-and-online-reviews-continues | not given | "Clear, obvious and upfront"; labels; gifts; brand responsibility |
| 6 | Meta newsroom post on gen AI transparency in ads — https://about.fb.com/news/2025/02/gen-ai-transparency-metas-ads-products/ | updated 01/06/2026 | "AI info" labels and exemptions |
| 7 | Google, My Ad Center Help — https://support.google.com/My-Ad-Center-Help/answer/17196133 | not given | Google Ads AI disclosure control |

Vault sources read: the 17/04/2026 brief; `.claude/agents/qa-compliance-reviewer.md`; `Resources/SOPs/QA Gate SOP.md`; `Resources/SOPs/Output Locale SOP.md` § QA severity; `Resources/SOPs/Sub-Agent Architecture SOP.md` § Web Fetch & Visual Eval for Sub-Agents; `Resources/SOPs/Persona Template SOP.md`; `.claude/skills/README.md`; `Vault/Memory/theme-name-map.md`; `Vault/Memory/tool-exceptions.md`; `Vault/Scripts/validate.sh` Check 20; `git log` of the persona file and the QA Gate SOP.
