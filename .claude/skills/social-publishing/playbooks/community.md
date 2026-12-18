# Community replies

The main session supplies comments, DMs, mentions and tags from the connectors. This playbook sorts them and drafts replies; the main session or the user posts them.

## Triage

Sort each interaction into one of three:

| Bucket | What goes here | What happens |
|---|---|---|
| Routine | questions, thanks, praise, simple complaints the brand voice guide covers | draft a reply |
| Escalate | sensitive, off-script or reputationally risky: anger that's building, a complaint about safety or harm, media or influencer contact, anything the escalation triggers name | to the user, with the reason; no reply drafted |
| Legal review first | anything touching financial claims, regulated products or consumer rights | draft the reply, then it goes to the `legal-copy` skill's review job, run by a fresh helper that did not write it, before it is posted |

Watch the thread, not only the comment: when a thread is turning, escalate before it becomes a problem.

## Drafting a reply

- Use the brand voice reference from the `brand-strategy` skill. Off-brand edge cases go to the main session for the `brand-strategy` skill.
- Short, specific, human. Answer what was asked. Don't promise what the brand hasn't approved.
- Run the `humaniser` skill on each draft.

## Community log

A running log, one row per notable interaction: date, platform, what was said (quoted), bucket, reply or escalation, outcome. Note sentiment patterns, not only single comments, and reposting chances for user-generated content (clearance first). Engagement patterns worth reporting go to the `analytics-reporting` skill.
