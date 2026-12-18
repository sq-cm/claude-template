# Draft

Writing a legal document or compliance wording from a settled brief. Run by one plain helper (SKILL.md § Who runs the work).

## Before drafting

1. Confirm the intake answers are in the kickoff (SKILL.md § Intake): jurisdictions, consumer-facing or B2B, data categories, special categories, the business facts, and the intended use.
2. Check SKILL.md § Absolute Escalation Triggers. A hit means that part is not drafted; hand it back with the trigger named.
3. Check each source the document relies on has a fetched-excerpt block. A missing block for a source whose currency is material gets the CURRENCY WARNING and that part stops.
4. Note every item on SKILL.md § Flag-and-Note Triggers that the document will contain. Each gets a written flag in the draft.

## Document skeletons

Use the standard sections for the type, then add the jurisdiction-specific ones. Leave out a section only when the facts show it doesn't apply, and say so in the reply. The full anatomy, with jurisdiction notes, is in `Resources/Research/legal-compliance-writer-brief.md` § 4.

| Document | Standard sections | Jurisdiction additions |
|---|---|---|
| **Privacy policy** | Who we are and what the policy covers (last updated date); what we collect (direct, automatic, third-party); how we use it (per purpose; for GDPR, the lawful basis per purpose); how we share it (recipients; "sold" or "shared"); cookies and tracking; retention; international transfers; your rights; children's privacy; security (no overclaiming); changes; contact and complaints, with regulator details | AU: APP 1 access and correction statement, APP 8 transfers, NDB scheme. US (CCPA/CPRA): "Do Not Sell or Share My Personal Information", categories sold or shared, financial incentives. EU: DPO contact if applicable, legal basis table, right to complain to a supervisory authority |
| **Terms and conditions** | What counts as acceptance; definitions; eligibility; description of services and licence scope; user obligations and acceptable use; payment terms; intellectual property and user content licence; disclaimers and limitation of liability; indemnification; suspension and termination; dispute resolution and governing law; changes; contact | AU (ACL): consumer guarantees can't be excluded for consumer contracts, no unfair contract terms, cooling-off and remedy provisions. EU: 14-day withdrawal for distance contracts, information requirements, Digital Content Directive for software. US: arbitration and class action waivers are a flag-and-note item |
| **Cookie notice** | What cookies are; types used (essential, functional, analytics, marketing); first-party and third-party; a table of each cookie (name, provider, purpose, type, duration); how to manage or withdraw consent; changes | EU: describe the consent mechanism, and match what the consent tool actually does |
| **NDA** | Parties; definition of confidential information; standard exclusions; obligations of the receiving party; permitted disclosure (required by law, with notice); term; return or destruction; remedies; governing law | Mutual or unilateral is settled at intake. The definition and exclusions are where disputes arise: negotiated deviations get a flag |
| **MSA** | Services under SOWs; payment terms; intellectual property (work-for-hire or licence, pre-existing IP); confidentiality; representations and warranties; indemnification; limitation of liability (cap, consequential loss, carve-outs); term and termination; dispute resolution; general provisions | Material liability or contested carve-outs, and indemnities in high-value contracts, are flag-and-note items |
| **SOW** | Scope and deliverables; timeline and milestones; acceptance criteria; fees and payment schedule; change order process; any project-specific IP that departs from the MSA | Must agree with the MSA it sits under |
| **Advertising compliance copy** (disclaimers, disclosures, testimonial and endorsement notices, pricing and subscription terms) | The disclosure the rule requires, placed where the reader sees it before acting | AU: ACL misleading or deceptive conduct, drip pricing and subscription rules. US: FTC Act Section 5, Endorsement Guides, Green Guides. EU: Consumer Rights, Unfair Terms and Omnibus Directives |

## Drafting discipline

- Define each term once and use it the same way throughout.
- Keep recitals and operative clauses distinct.
- Write conditions and carve-outs explicitly; cross-reference by clause number and check every cross-reference resolves.
- Quote statutory obligations from the supplied excerpts; don't approximate them.
- Draft only what the client actually does. A practice you can't confirm from the facts is `[TBD]`, not assumed.
- A live privacy, cookie or terms page: write the consent categories and required disclosures so the page spec (@{UXUIDesigner}) and the build (`webflow`) can match them exactly.

## Before handoff

1. The disclaimer from SKILL.md § Mandatory Disclaimer is the cover notation, dated, word for word.
2. Every required jurisdiction-specific section is present.
3. Every flag is written next to the provision it concerns, with the risk and why counsel should look.
4. Every money figure is a placeholder in the SKILL.md § Monetary and Threshold Placeholders form.
5. No "lawful", "compliant" or "enforceable" conclusion appears anywhere.
6. `verification-before-completion`, then a `humaniser` plain-language pass that keeps defined terms and accuracy intact. A further readability pass on client-facing copy goes to `copywriting`, inside the accuracy constraints you list.
7. Marketing claims in the document go to a separate `review` job in a fresh helper.
