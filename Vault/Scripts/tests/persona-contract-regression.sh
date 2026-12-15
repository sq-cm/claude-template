#!/usr/bin/env bash
# Regression test for who-decides-what contracts written in Markdown.
# Reads the real documents, checks the named sections, then checks that
# deliberately broken in-memory copies fail on the assertion that guards them.
#
# meta-ads: whether a financial claim is legally defensible is reserved for
# qualified counsel. The Legal and Compliance Writer identifies risk, guides
# drafting and escalates; its review and the QA Gate are not legal clearance.
#
# /hire: the Step 4 checklist, the Roster Drift SOP adjuncts and the Velora
# demo template name every roster surface a hire touches (the Learn page's
# TEAM record, FAMILY_MAP, totals and LAST_SYNCED; the README headcount; the
# validator's counters), and Step 4 runs approve, apply, validate, commit,
# announce in that order. A document check only: Learn's JavaScript and the
# validator are not run.
#
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

SKILL=".claude/skills/meta-ads/SKILL.md"
PLAYBOOK=".claude/skills/meta-ads/playbooks/spec-review.md"
PERSONA=".claude/agents/legal-compliance-writer.md"
HIRE=".claude/commands/hire.md"
DRIFT="Resources/SOPs/Roster Drift SOP.md"
DEMO="Resources/Onboarding/Demos/Demo - Velora Studio - Hire Paid Media Specialist/02 Working/roster-announcement-template.md"
for f in "$SKILL" "$PLAYBOOK" "$PERSONA" "$HIRE" "$DRIFT" "$DEMO"; do
  [ -f "$f" ] || { echo "Cannot find $f. Run this from the repo root."; exit 2; }
done
command -v python3 >/dev/null 2>&1 || { echo "python3 not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/persona-contract-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

cat > "$T/meta_ads.py" <<'PY'
import re
import sys

skill_path, playbook_path, persona_path = sys.argv[1:4]


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def section(text, heading):
    """Body of a '## heading' section, or None when the heading is missing."""
    m = re.search(r"^## " + re.escape(heading) + r"[ \t]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    return m.group(1) if m else None


def line_starting(body, prefix):
    for line in body.splitlines():
        if line.startswith(prefix):
            return line
    return None


def failures(skill, playbook, persona):
    """Names of the assertions these three documents fail."""
    out = []

    def check(name, ok):
        if not ok:
            out.append(name)

    rules = section(skill, "Studio rules")
    review = section(skill, "Review")
    flags = section(playbook, "Compliance flag format")
    check("skill-heading-studio-rules", rules is not None)
    check("skill-heading-review", review is not None)
    check("playbook-heading-compliance-flag-format", flags is not None)
    if rules is None or review is None or flags is None:
        return out

    flag = line_starting(rules, "- **Flag, don't adjudicate.**")
    check("skill-flag-bullet-present", flag is not None)
    flag = flag or ""
    path_forward = line_starting(flags, "- **Path forward:**") or ""
    route = line_starting(flags, "- **Route:**") or ""

    # The two former delegations are gone. Matched without the persona's
    # themed name, which the name map can change.
    check("skill-no-adjudication-delegation", not re.search(r"['’]s call\b", flag))
    check("playbook-no-decide-delegation", "needs to decide" not in flags)

    # Legal defensibility is reserved for qualified counsel.
    check("skill-counsel-reserved", "reserved for qualified counsel" in flag)
    check("skill-counsel-flagged-to-user-or-client",
          re.search(r"flagged to the user or client", flag) is not None)
    check("playbook-counsel-flagged-to-user-or-client",
          re.search(r"flag it to the user or client for qualified counsel", path_forward) is not None)

    # The legal writer keeps risk identification, drafting guidance and escalation.
    check("skill-legal-writer-risk-and-escalation",
          "@{LegalComplianceWriter}" in flag
          and "identifies the risk" in flag
          and "drafting guidance" in flag
          and "escalated" in flag)
    check("skill-review-before-client", "before the client sees them" in flag)
    check("playbook-route-legal-writer-before-client",
          "@{LegalComplianceWriter}" in route and "before the client sees it" in route)

    # A finding still carries the issue, the rule and a next step.
    check("skill-finding-names-issue-rule-way-forward",
          "names the issue" in flag and "rule or policy" in flag and "way forward" in flag)
    check("playbook-flag-keeps-what-and-why",
          line_starting(flags, "- **What:**") is not None
          and line_starting(flags, "- **Why it's a risk:**") is not None)
    check("playbook-mitigation-is-not-a-determination",
          "proposed risk mitigation" in path_forward
          and "not a legal determination" in path_forward)

    # Neither review is legal clearance.
    check("skill-not-legal-clearance", "QA Gate are not legal clearance" in flag)
    check("playbook-not-legal-clearance", "QA Gate after it are not legal clearance" in flags)

    # Routing that must not move: legal writer, then QA; format checks skip checkpoints.
    check("skill-legal-writer-then-qa",
          "go through @{LegalComplianceWriter} and then the QA Gate" in review)
    check("playbook-legal-review-then-qa", "and then the QA Gate" in flags)
    check("skill-format-checks-skip-checkpoints",
          "Standard spec reviews and format checks skip checkpoints." in review)

    # The persona this depends on refuses the determination and escalates.
    check("persona-no-lawful-unlawful-conclusion",
          'never states a "lawful/unlawful" conclusion' in persona)
    check("persona-escalates-to-qualified-counsel", "escalate to qualified counsel" in persona)
    return out


skill, playbook, persona = read(skill_path), read(playbook_path), read(persona_path)
bad = 0

real = failures(skill, playbook, persona)
if real:
    bad += 1
    for name in real:
        print("FAIL: real documents: " + name)
else:
    print("PASS: real documents meet the meta-ads legal-determination contract")

OLD_FLAG_TAIL = ("Whether a financial claim is legally defensible is "
                 "@{LegalComplianceWriter}'s call, and findings go through Lex "
                 "before the client sees them.")


def swap(text, old, new):
    """Replace exactly one occurrence; None when the anchor is not there once."""
    return text.replace(old, new, 1) if text.count(old) == 1 else None


def sub_line(text, prefix, new_line):
    """Replace the one line that starts with prefix."""
    lines = text.split("\n")
    hits = [i for i, line in enumerate(lines) if line.startswith(prefix)]
    if len(hits) != 1:
        return None
    lines[hits[0]] = new_line
    return "\n".join(lines)


flag_now = line_starting(section(skill, "Studio rules") or "", "- **Flag, don't adjudicate.**") or ""
flag_head = flag_now.split(" and a way forward.")[0] + " and a way forward. "

# (label, assertion that must fire, mutated skill, mutated playbook, mutated persona)
mutations = [
    ("former skill delegation restored", "skill-no-adjudication-delegation",
     sub_line(skill, "- **Flag, don't adjudicate.**", flag_head + OLD_FLAG_TAIL), playbook, persona),
    ("former playbook delegation restored", "playbook-no-decide-delegation",
     skill,
     sub_line(playbook, "- **Path forward:**",
              "- **Path forward:** what would make it acceptable, or what Lex needs to decide."),
     persona),
    ("counsel reservation removed from the skill", "skill-counsel-reserved",
     swap(skill, "reserved for qualified counsel", "settled inside the team"), playbook, persona),
    ("counsel flag removed from the playbook", "playbook-counsel-flagged-to-user-or-client",
     skill, swap(playbook, "flag it to the user or client for qualified counsel", "leave it open"), persona),
    ("QA approval stands in for legal sign-off (skill)", "skill-not-legal-clearance",
     swap(skill, "QA Gate are not legal clearance", "QA Gate are the legal sign-off"), playbook, persona),
    ("QA approval stands in for legal sign-off (playbook)", "playbook-not-legal-clearance",
     skill, swap(playbook, "QA Gate after it are not legal clearance", "QA Gate after it are the legal sign-off"),
     persona),
    ("mitigation presented as a determination", "playbook-mitigation-is-not-a-determination",
     skill, swap(playbook, "not a legal determination", "the legal determination"), persona),
    ("legal writer's risk role removed", "skill-legal-writer-risk-and-escalation",
     swap(skill, "identifies the risk", "notes the wording"), playbook, persona),
    ("review before the client removed", "skill-review-before-client",
     swap(skill, "before the client sees them", "when time allows"), playbook, persona),
    ("playbook route to the legal writer removed", "playbook-route-legal-writer-before-client",
     skill, sub_line(playbook, "- **Route:**", "- **Route:** straight to the client."), persona),
    ("legal review before QA removed", "skill-legal-writer-then-qa",
     swap(skill, "go through @{LegalComplianceWriter} and then the QA Gate", "go to the QA Gate"),
     playbook, persona),
    ("format checks made to take checkpoints", "skill-format-checks-skip-checkpoints",
     swap(skill, "Standard spec reviews and format checks skip checkpoints.",
          "Standard spec reviews and format checks take Checkpoint A."), playbook, persona),
    ("persona escalation to counsel removed", "persona-escalates-to-qualified-counsel",
     skill, playbook, swap(persona, "escalate to qualified counsel", "resolve in-house")),
    ("persona allowed a lawful/unlawful conclusion", "persona-no-lawful-unlawful-conclusion",
     skill, playbook,
     swap(persona, 'never states a "lawful/unlawful" conclusion', 'may state a "lawful/unlawful" conclusion')),
    ("skill Review heading missing", "skill-heading-review",
     swap(skill, "\n## Review\n", "\n### Review\n"), playbook, persona),
    ("playbook Compliance flag format heading missing", "playbook-heading-compliance-flag-format",
     skill, swap(playbook, "\n## Compliance flag format\n", "\n### Compliance flag format\n"), persona),
    ("skill Studio rules heading missing", "skill-heading-studio-rules",
     swap(skill, "\n## Studio rules\n", "\n### Studio rules\n"), playbook, persona),
    ("flag bullet renamed", "skill-flag-bullet-present",
     swap(skill, "- **Flag, don't adjudicate.**", "- **Flag with care.**"), playbook, persona),
    ("counsel question no longer flagged to the user or client", "skill-counsel-flagged-to-user-or-client",
     swap(skill, "flagged to the user or client", "parked"), playbook, persona),
    ("finding no longer names the issue", "skill-finding-names-issue-rule-way-forward",
     swap(skill, "names the issue", "mentions something"), playbook, persona),
    ("playbook flag loses its quoted wording", "playbook-flag-keeps-what-and-why",
     skill, sub_line(playbook, "- **What:**", "- **Words:** a summary."), persona),
    ("playbook drops legal review before QA", "playbook-legal-review-then-qa",
     skill, swap(playbook, "passes Lex and then the QA Gate", "passes the QA Gate"), persona),
]

for label, expected, m_skill, m_playbook, m_persona in mutations:
    if m_skill is None or m_playbook is None or m_persona is None:
        bad += 1
        print("FAIL: broken copy not built (anchor text missing): " + label)
        continue
    got = failures(m_skill, m_playbook, m_persona)
    if expected in got:
        print("PASS: broken copy rejected by " + expected + ": " + label)
    else:
        bad += 1
        print("FAIL: broken copy not rejected by " + expected + ": " + label)

sys.exit(1 if bad else 0)
PY

cat > "$T/hire_roster.py" <<'PY'
import re
import sys

hire_path, drift_path, demo_path = sys.argv[1:4]


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def block(text, heading_line):
    """Body under an exact heading line, up to the next heading of any level, or None."""
    lines = text.split("\n")
    hits = [i for i, line in enumerate(lines) if line.rstrip() == heading_line]
    if len(hits) != 1:
        return None
    body = []
    for line in lines[hits[0] + 1:]:
        if re.match(r"#{1,6} ", line):
            break
        body.append(line)
    return "\n".join(body)


def line_with(body, needle):
    hits = [line for line in body.split("\n") if needle in line]
    return hits[0] if len(hits) == 1 else None


STEP4 = "### Step 4 — Roster update & announcement"
LEARN_ADJUNCT = "### Adjunct — Learn guide `TEAM` array (per-hire touchpoint)"
TRIPWIRE_ADJUNCT = "### Adjunct: `TRIPWIRE_AGENT_COUNT` (per-roster-change touchpoint)"

TEAM_FIELDS = ["name", "role", "token", "core", "tags", "desc", "prompt", "expertise", "constraints"]
COUNTERS = ["TRIPWIRE_AGENT_COUNT", "FABLE_PIN_COUNT", "OPUS55_PIN_COUNT",
            "XHIGH_EFFORT_COUNT", "HIGH_EFFORT_COUNT", "MEDIUM_EFFORT_COUNT"]
VALIDATE = "bash Vault/Scripts/validate.sh"
PAUSE4 = "[PAUSE 4"
APPLY = "apply the roster changes"
COMMIT = "Commit, then"
ANNOUNCE = "post the announcement"
ONLY_FILE = "the only file to update"


def failures(hire, drift, demo):
    """Names of the assertions these three documents fail."""
    out = []

    def check(name, ok):
        if not ok:
            out.append(name)

    step = block(hire, STEP4)
    learn = block(drift, LEARN_ADJUNCT)
    tripwire = block(drift, TRIPWIRE_ADJUNCT)
    check("hire-heading-step-4", step is not None)
    check("drift-heading-learn-adjunct", learn is not None)
    check("drift-heading-tripwire-adjunct", tripwire is not None)
    if step is None or learn is None or tripwire is None:
        return out

    # /hire Step 4: the Learn page's four surfaces.
    check("hire-names-learn-page", "`Resources/Learn/index.html`" in step)
    team = line_with(step, "`TEAM` JS array")
    check("hire-team-bullet-present", team is not None)
    team = team or ""
    for field in TEAM_FIELDS:
        check("hire-team-field-" + field, "`" + field + "`" in team)
    family = line_with(step, "`FAMILY_MAP`") or ""
    check("hire-names-family-map", "`FAMILY_MAP`" in family)
    check("hire-family-map-uses-existing-families-key", "existing `FAMILIES` key" in family)
    totals = line_with(step, "Displayed roster totals") or ""
    check("hire-names-displayed-roster-totals", "Displayed roster totals" in totals)
    check("hire-roster-totals-specialists-and-full-roster", "(N)" in totals and "(N+1)" in totals)
    stamp = [line for line in step.split("\n") if line.lstrip().startswith("- `LAST_SYNCED`")]
    check("hire-names-last-synced", len(stamp) == 1)
    check("hire-last-synced-set-to-planned-commit-date",
          len(stamp) == 1 and "planned commit date" in stamp[0] and "author date" in stamp[0])

    # /hire Step 4: README headcount and the validator's counters.
    readme = line_with(step, "`README.md`") or ""
    check("hire-readme-roster-row", "roster table row" in readme)
    check("hire-readme-team-member-count", "team members" in readme)
    check("hire-readme-requirements-and-fallback-figures",
          "under Requirements" in readme and "`.claude/agents/senior-adviser.md`" in readme
          and "`OPUS55_PIN_COUNT=16`" in readme)
    onboarding = line_with(step, "Onboarding headcounts") or ""
    check("hire-names-onboarding-headcounts",
          "`Resources/Onboarding/SETUP.md`" in onboarding
          and "`Resources/Onboarding/team-onboarding-guide.md`" in onboarding
          and "`Resources/Onboarding/minimum-viable-roster.md`" in onboarding)
    check("hire-names-validator-file", "`Vault/Scripts/validate.sh`" in step)
    for counter in COUNTERS:
        check("hire-counter-" + counter, "`" + counter + "`" in step)

    # /hire Step 4: approve, apply, validate, commit, announce, in that order.
    after = step.split(PAUSE4, 1)[1] if step.count(PAUSE4) == 1 else None
    check("hire-pause-4-present-once", after is not None)
    after = after or ""
    order = [after.find(APPLY), after.find(VALIDATE), after.find(COMMIT), after.find(ANNOUNCE)]
    check("hire-order-approve-apply-validate-commit-announce",
          all(pos >= 0 for pos in order) and order == sorted(order) and len(set(order)) == 4)
    check("hire-validation-failures-fixed-before-commit",
          "Fix every failure and every roster warning before committing" in after)

    # /hire Step 4: the Learn freshness stamp is a two-phase check.
    check("hire-last-synced-pins-author-date", "author date" in step)
    check("hire-interim-freshness-warning-expected", "is expected at this point" in after)
    check("hire-validator-re-run-after-commit",
          after.count(VALIDATE) >= 2 and "require that warning gone" in after)
    check("hire-recheck-after-rebase-or-squash", "rebase or squash-merge" in after)

    # /hire: what the change must leave alone.
    check("hire-four-pauses", all(hire.count("[PAUSE %d" % n) == 1 for n in (1, 2, 3, 4)))
    check("hire-teammate-clone-check", "**Teammate clone check:**" in hire)
    check("hire-default-tier-counters-rule",
          "`OPUS55_PIN_COUNT` and `MEDIUM_EFFORT_COUNT` — increment both for every default-tier hire" in step)
    check("hire-drift-checks-re-run", "Re-run the [Roster Drift SOP]" in after)

    # Roster Drift SOP adjuncts name the same surfaces.
    for field in TEAM_FIELDS:
        check("drift-team-field-" + field, "`" + field + "`" in learn)
    check("drift-names-family-map", "`FAMILY_MAP`" in learn and "existing `FAMILIES` key" in learn)
    check("drift-names-roster-totals", "displayed roster totals" in learn)
    check("drift-names-last-synced", "`LAST_SYNCED`" in learn and "author date" in learn)
    check("drift-names-readme-headcount", "`README.md`" in learn and "team-member count" in learn)
    check("drift-validate-before-commit", VALIDATE in learn and "before committing" in learn)
    for counter in COUNTERS:
        check("drift-counter-" + counter, "`" + counter + "`" in tripwire)
    check("drift-tripwire-never-softened", "Never soften or remove the check itself" in tripwire)

    # The Velora demo template no longer says one file is enough.
    check("demo-no-only-file-claim", ONLY_FILE not in demo)
    check("demo-names-name-map", "`Vault/Memory/theme-name-map.md`" in demo)
    check("demo-names-learn-surfaces",
          "`Resources/Learn/index.html`" in demo and "`TEAM`" in demo
          and "`FAMILY_MAP`" in demo and "`LAST_SYNCED`" in demo)
    check("demo-names-readme-headcount", "`README.md`" in demo and "team-member count" in demo)
    check("demo-names-validator-counters",
          "`Vault/Scripts/validate.sh`" in demo and "`TRIPWIRE_AGENT_COUNT`" in demo)
    check("demo-validate-before-commit", VALIDATE in demo and "before the commit" in demo)
    check("demo-changes-no-live-file", "this demo changes none of them" in demo)
    check("demo-roster-table-row-kept",
          "| `@{PaidMediaSpecialist}` | Reed | Paid Media Specialist | .claude/agents/paid-media-specialist.md |" in demo)
    return out


hire, drift, demo = read(hire_path), read(drift_path), read(demo_path)
bad = 0

real = failures(hire, drift, demo)
if real:
    bad += 1
    for name in real:
        print("FAIL: real documents: " + name)
else:
    print("PASS: real documents meet the hiring-touchpoint contract")


def swap(text, old, new):
    """Replace exactly one occurrence; None when the anchor is not there once."""
    return text.replace(old, new, 1) if text.count(old) == 1 else None


def remove_all(text, old):
    """Remove every occurrence; None when there is none to remove."""
    return text.replace(old, "") if old in text else None


def within(text, heading_line, change):
    """Apply change() to the body under heading_line only."""
    body = block(text, heading_line)
    if body is None or text.count(body) != 1:
        return None
    new_body = change(body)
    return None if new_body is None else text.replace(body, new_body, 1)


# (label, assertion that must fire, mutated hire.md, mutated SOP, mutated demo)
mutations = []
for field in TEAM_FIELDS:
    mutations.append(("TEAM field %s dropped from /hire" % field, "hire-team-field-" + field,
                      within(hire, STEP4, lambda b, f=field: remove_all(b, "`" + f + "`")), drift, demo))
for counter in COUNTERS:
    mutations.append(("%s dropped from /hire" % counter, "hire-counter-" + counter,
                      within(hire, STEP4, lambda b, c=counter: remove_all(b, "`" + c + "`")), drift, demo))
mutations += [
    ("FAMILY_MAP dropped from /hire", "hire-names-family-map",
     within(hire, STEP4, lambda b: remove_all(b, "`FAMILY_MAP`")), drift, demo),
    ("FAMILIES key rule dropped from /hire", "hire-family-map-uses-existing-families-key",
     swap(hire, "existing `FAMILIES` key", "new family name"), drift, demo),
    ("LAST_SYNCED dropped from /hire", "hire-names-last-synced",
     within(hire, STEP4, lambda b: remove_all(b, "`LAST_SYNCED`")), drift, demo),
    ("roster totals dropped from /hire", "hire-names-displayed-roster-totals",
     swap(hire, "Displayed roster totals", "Other figures"), drift, demo),
    ("LAST_SYNCED sub-bullet deleted from /hire", "hire-names-last-synced",
     within(hire, STEP4, lambda b: "\n".join(
         line for line in b.split("\n") if not line.lstrip().startswith("- `LAST_SYNCED`"))), drift, demo),
    ("LAST_SYNCED no longer tied to the commit date", "hire-last-synced-set-to-planned-commit-date",
     swap(hire, "set it to the planned commit date", "set it to any date"), drift, demo),
    ("full-roster total dropped from /hire", "hire-roster-totals-specialists-and-full-roster",
     swap(hire, " and the full-roster count that includes the Orchestrator (N+1)", ""), drift, demo),
    ("README roster row dropped from /hire", "hire-readme-roster-row",
     swap(hire, "the roster table row, ", ""), drift, demo),
    ("fallback figures dropped from /hire", "hire-readme-requirements-and-fallback-figures",
     swap(hire, "`OPUS55_PIN_COUNT=16`", "the counters"), drift, demo),
    ("onboarding headcounts dropped from /hire", "hire-names-onboarding-headcounts",
     swap(hire, "`Resources/Onboarding/team-onboarding-guide.md`", "the guide"), drift, demo),
    ("interim freshness warning no longer expected", "hire-interim-freshness-warning-expected",
     swap(hire, "is expected at this point", "must be fixed now"), drift, demo),
    ("re-check after rebase or squash dropped", "hire-recheck-after-rebase-or-squash",
     swap(hire, "rebase or squash-merge", "long weekend"), drift, demo),
    ("README headcount dropped from /hire", "hire-readme-team-member-count",
     within(hire, STEP4, lambda b: remove_all(b, "team members")), drift, demo),
    ("announcement posted before validation", "hire-order-approve-apply-validate-commit-announce",
     swap(hire, "apply the roster changes; do not commit or announce yet.",
          "apply the roster changes and post the announcement."), drift, demo),
    ("validation moved after the commit", "hire-order-approve-apply-validate-commit-announce",
     swap(hire, "4. Run `bash Vault/Scripts/validate.sh`.", "4. Commit, then carry on."), drift, demo),
    ("warnings allowed into the commit", "hire-validation-failures-fixed-before-commit",
     swap(hire, "Fix every failure and every roster warning before committing",
          "Note any failure and commit anyway"), drift, demo),
    ("second validator run dropped", "hire-validator-re-run-after-commit",
     swap(hire, "require that warning gone", "move on"), drift, demo),
    ("a pause removed", "hire-four-pauses", swap(hire, "[PAUSE 2", "[STEP 2"), drift, demo),
    ("Step 4 heading missing", "hire-heading-step-4",
     swap(hire, STEP4, "### Step 4 — Wrap up"), drift, demo),
    ("FAMILY_MAP dropped from the Roster Drift SOP", "drift-names-family-map",
     hire, within(drift, LEARN_ADJUNCT, lambda b: remove_all(b, "`FAMILY_MAP`")), demo),
    ("TEAM field core dropped from the Roster Drift SOP", "drift-team-field-core",
     hire, within(drift, LEARN_ADJUNCT, lambda b: remove_all(b, "`core`")), demo),
    ("LAST_SYNCED dropped from the Roster Drift SOP", "drift-names-last-synced",
     hire, within(drift, LEARN_ADJUNCT, lambda b: remove_all(b, "`LAST_SYNCED`")), demo),
    ("effort counter dropped from the Roster Drift SOP", "drift-counter-XHIGH_EFFORT_COUNT",
     hire, within(drift, TRIPWIRE_ADJUNCT, lambda b: remove_all(b, "`XHIGH_EFFORT_COUNT`")), demo),
    ("validate-before-commit dropped from the Roster Drift SOP", "drift-validate-before-commit",
     hire, within(drift, LEARN_ADJUNCT, lambda b: remove_all(b, "before committing")), demo),
    ("only-file claim restored in the demo", "demo-no-only-file-claim",
     hire, drift, swap(demo, "and that is not the only file:", "the only file to update. Also:")),
    ("validator counters dropped from the demo", "demo-names-validator-counters",
     hire, drift, remove_all(demo, "`TRIPWIRE_AGENT_COUNT`")),
    ("Learn surfaces dropped from the demo", "demo-names-learn-surfaces",
     hire, drift, remove_all(demo, "`FAMILY_MAP`")),
]

for label, expected, m_hire, m_drift, m_demo in mutations:
    if m_hire is None or m_drift is None or m_demo is None \
            or (m_hire, m_drift, m_demo) == (hire, drift, demo):
        bad += 1
        print("FAIL: broken copy not built (anchor text missing): " + label)
        continue
    got = failures(m_hire, m_drift, m_demo)
    if expected in got:
        print("PASS: broken copy rejected by " + expected + ": " + label)
    else:
        bad += 1
        print("FAIL: broken copy not rejected by " + expected + ": " + label)

sys.exit(1 if bad else 0)
PY

FAILED=0
python3 "$T/meta_ads.py" "$SKILL" "$PLAYBOOK" "$PERSONA" || FAILED=1
python3 "$T/hire_roster.py" "$HIRE" "$DRIFT" "$DEMO" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
