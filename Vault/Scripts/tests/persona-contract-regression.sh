#!/usr/bin/env bash
# Regression test for who-decides-what contracts written in Markdown.
# Reads the real documents, checks the named sections, then checks that
# deliberately broken in-memory copies fail on the assertion that guards them.
#
# meta-ads: whether a financial claim is legally defensible is reserved for
# qualified counsel. The Legal and Compliance Writer identifies risk, guides
# drafting and escalates; its review and the QA Gate are not legal clearance.
#
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

SKILL=".claude/skills/meta-ads/SKILL.md"
PLAYBOOK=".claude/skills/meta-ads/playbooks/spec-review.md"
PERSONA=".claude/agents/legal-compliance-writer.md"
for f in "$SKILL" "$PLAYBOOK" "$PERSONA"; do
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

FAILED=0
python3 "$T/meta_ads.py" "$SKILL" "$PLAYBOOK" "$PERSONA" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
