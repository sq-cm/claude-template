#!/usr/bin/env bash
# Regression test for delivery contracts written in Markdown.
# Reads the real documents, checks the named sections, then checks that
# deliberately broken in-memory copies fail on the check that guards them.
#
# Session queue template: a blocked row stops the queue. The pick rule and
# the delete rule are read out of the template's own wording and then run
# over synthetic queue tables, so the tables test the document, not a
# separate model of it. No live queue is read and no session is started.
#
# Orchestrator PM Handoff SOP: a task closes only on the evidence that
# applied to it (checkpoints, an authorised exception, a QA PASS where the
# Gate applies) and after the Orchestrator has confirmed the handoff. The
# closure and escalation rules are read from the SOP's wording the same way
# and run over synthetic handoffs.
#
# Plan 266, unattended diagnostics: the queue template's Reporting problems
# section and the Sub-Agent Architecture SOP's Long unattended runs item 6
# each carry the same sanitisation rule (what the Orchestrator removes, what
# it keeps, the [removed] marker, the summary fallback, the routes it covers)
# and neither asks for exact error text. Only the documents' wording is
# checked; no sanitiser is modelled and no real log is read. Broken copies
# are run against a synthetic conforming fixture every time, and against the
# real documents once those pass.
#
# Review rule: the Advisor Checkpoints SOP owns the three-row table, the
# two-review cap, the unsure default and its single exception, and AGENTS.md
# carries the same cap and the client-work row. Wording only is checked.
#
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

TEMPLATE=".claude/skills/queue/queue-template.md"
HANDOFF_SOP="Resources/SOPs/Orchestrator PM Handoff SOP.md"
UNATTENDED_SOP="Resources/SOPs/Sub-Agent Architecture SOP.md"
RULE_SOP="Resources/SOPs/Advisor Checkpoints SOP.md"
AGENTS_MD="AGENTS.md"
for f in "$TEMPLATE" "$HANDOFF_SOP" "$UNATTENDED_SOP" "$RULE_SOP" "$AGENTS_MD"; do
  [ -f "$f" ] || { echo "Cannot find $f. Run this from the repo root."; exit 2; }
done
command -v python3 >/dev/null 2>&1 || { echo "python3 not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/delivery-contract-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

cat > "$T/queue_template.py" <<'PY'
import re
import sys

with open(sys.argv[1], encoding="utf-8") as fh:
    template = fh.read()


def section(text, heading):
    """Body of a '## heading' section, or None when the heading is missing."""
    m = re.search(r"^## " + re.escape(heading) + r"[ \t]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    return m.group(1) if m else None


def line_starting(body, prefix):
    for line in body.splitlines():
        if line.startswith(prefix):
            return line
    return None


PICK_NEW = "Find the first row in the table whose status is not `DONE`"
PICK_OLD = "Take the first row in the table whose status is `TODO`"
LEADING_WORD = "A status is the first word of its cell"
STOP_ALL = "Anything else (`BLOCKED`, or a status you don't recognise) \u2192 stop here"
STOP_BLOCKED_ONLY = "`BLOCKED` \u2192 stop here"
EMPTY_NEW = "Every row is `DONE`:"
EMPTY_OLD = "No row is `TODO`:"
NOT_DONE_BRANCH = "Any row that is not `DONE`"


def policy(text):
    """The pick and delete rules as this copy of the template words them."""
    steps = section(text, "What you do") or ""
    pick = line_starting(steps, "1. **Pick your part.**") or ""
    empty = (section(text, "Queue empty") or "").strip()
    return {
        "pick": "first-not-done" if PICK_NEW in pick else ("first-todo" if PICK_OLD in pick else "unknown"),
        "leading_word": LEADING_WORD in pick,
        "stop": "any-other-status" if STOP_ALL in pick else ("blocked-only" if STOP_BLOCKED_ONLY in pick else "unknown"),
        "delete": "all-done" if empty.startswith(EMPTY_NEW) else ("no-todo" if empty.startswith(EMPTY_OLD) else "unknown"),
    }


def statuses(table, leading_word):
    """Status of each data row of a Markdown queue table."""
    out = []
    for line in table.strip().splitlines()[2:]:
        cell = line.strip().strip("|").split("|")[-1].strip()
        out.append(cell.split()[0] if (leading_word and cell) else cell)
    return out


def decide(table, pol):
    """What step 1 does with this table under pol: (action, row number)."""
    rows = statuses(table, pol["leading_word"])
    if pol["pick"] == "first-not-done":
        for i, status in enumerate(rows):
            if status == "DONE":
                continue
            if status == "TODO":
                return ("run", i + 1)
            if pol["stop"] == "any-other-status":
                return ("stop", i + 1)
            if pol["stop"] == "blocked-only":
                if status == "BLOCKED":
                    return ("stop", i + 1)
                continue  # a status the wording does not cover is passed over
            return ("unknown", None)
        return ("empty", None)
    if pol["pick"] == "first-todo":
        todo = [i for i, status in enumerate(rows) if status == "TODO"]
        return ("run", todo[0] + 1) if todo else ("empty", None)
    return ("unknown", None)


def deletes(table, pol):
    """Whether Queue empty, as worded, deletes the queue file for this table."""
    rows = statuses(table, pol["leading_word"])
    if pol["delete"] == "all-done":
        return all(status == "DONE" for status in rows)
    if pol["delete"] == "no-todo":
        return "TODO" not in rows
    return None


HEAD = "| # | Part | Status |\n| :- | :- | :- |\n"


def table(*cells):
    return HEAD + "".join("| %d | part %d | %s |\n" % (i + 1, i + 1, c) for i, c in enumerate(cells))


# (name, table, expected step-1 result (action, row), expected "file deleted")
SCENARIOS = [
    ("todo-after-blocked-is-not-picked", table("DONE", "BLOCKED", "TODO"), ("stop", 2), False),
    ("earlier-rows-all-done-advances", table("DONE", "DONE", "TODO"), ("run", 3), False),
    ("all-blocked-keeps-file-and-launches-nothing", table("BLOCKED", "BLOCKED"), ("stop", 1), False),
    ("partly-blocked-with-no-todo-keeps-file", table("DONE", "BLOCKED"), ("stop", 2), False),
    ("all-done-is-the-only-deletion", table("DONE", "DONE"), ("empty", None), True),
    ("status-is-the-leading-word-of-a-live-cell",
     table("DONE 15/12/2026 — 243 PR #474 `ac6af63`. None blocked.", "TODO"), ("run", 2), False),
    ("dated-blocked-cell-stops",
     table("DONE 15/12/2026 — PR #1", "BLOCKED 15/12/2026 — waiting on a ruling", "TODO"), ("stop", 2), False),
    ("unrecognised-status-fails-closed", table("DONE", "IN PROGRESS", "TODO"), ("stop", 2), False),
]


def failures(text):
    """Names of the checks this copy of the template fails."""
    out = []

    def check(name, ok):
        if not ok:
            out.append(name)

    steps = section(text, "What you do")
    empty = section(text, "Queue empty")
    stop = section(text, "If you have to stop")
    soft = section(text, "The 200k soft limit")
    check("heading-what-you-do", steps is not None)
    check("heading-queue-empty", empty is not None)
    check("heading-if-you-have-to-stop", stop is not None)
    check("heading-soft-limit", soft is not None)
    if steps is None or empty is None or stop is None or soft is None:
        return out
    pick = line_starting(steps, "1. **Pick your part.**")
    check("pick-step-present", pick is not None)
    pick = pick or ""

    # The premise the ordering fix rests on.
    check("parts-strictly-one-at-a-time", "- Strictly one part at a time." in text)

    # Pick your part: wording.
    check("pick-first-row-not-done", PICK_NEW in pick and PICK_OLD not in pick)
    check("pick-status-is-leading-word", LEADING_WORD in pick)
    check("pick-any-other-status-stops", STOP_ALL in pick)
    check("pick-stop-reports-row-and-reason", "tell the user which row it is and its reason" in pick)
    check("pick-stop-changes-no-row", "change no row" in pick)
    check("pick-stop-keeps-file-and-mirror", "keep this file and the mirror" in pick)
    check("pick-stop-launches-nothing", "don't start a session" in pick)
    check("pick-stop-is-not-if-you-have-to-stop", 'This is not "If you have to stop"' in pick)
    check("resume-only-on-user-resolution",
          "Only the user's resolution" in pick and "back to `TODO`" in pick and "re-test in step 2" in pick)

    # Queue empty: wording. Closing the mirror, "finished" and the deletion
    # belong to the all-DONE branch alone.
    body = empty.strip()
    check("empty-only-when-every-row-done", body.startswith(EMPTY_NEW))
    done_branch, sep, other_branch = body.partition(NOT_DONE_BRANCH)
    check("empty-has-a-not-done-branch", sep != "")
    check("empty-all-done-closes-mirror-finishes-deletes",
          "close the mirror list" in done_branch
          and "the queue is finished" in done_branch
          and "delete this file" in done_branch
          and "don't launch anything" in done_branch)
    check("empty-not-done-branch-keeps-file-and-mirror",
          sep != ""
          and "keep this file and the mirror" in other_branch
          and "close the mirror" not in other_branch
          and "finished" not in other_branch
          and "delete this file" not in other_branch)
    check("empty-still-shows-problem-lines", "Vault/Logs/problems.md" in done_branch)

    # The file's own header note agrees with the delete rule.
    header = text.splitlines()[2] if len(text.splitlines()) > 2 else ""
    check("header-note-delete-only-when-all-done",
          "delete it only when every row is `DONE`" in header
          and "delete it when the queue is empty" not in text)

    # Sections the change must leave alone.
    check("stop-section-still-marks-row-blocked", "Mark the part's row `BLOCKED" in stop)
    check("soft-limit-still-hands-off", "/handoff-save" in soft)

    # The rules as worded, run over synthetic queue tables.
    pol = policy(text)
    for name, tbl, expected, deleted in SCENARIOS:
        check("table-" + name, decide(tbl, pol) == expected)
        check("delete-" + name, deletes(tbl, pol) is deleted)
    return out


bad = 0
real = failures(template)
if real:
    bad += 1
    for name in real:
        print("FAIL: real template: " + name)
else:
    print("PASS: real template meets the blocked-queue contract (%d table scenarios)" % len(SCENARIOS))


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


OLD_PICK = ("1. **Pick your part.** Take the first row in the table whose status is `TODO`. "
            'None left → "Queue empty".')
OLD_EMPTY = ("No row is `TODO`: close the mirror list if there is one, tell the user the queue is "
             "finished with one line per part (PR number, output, or blocked reason), show the lines "
             "in `Vault/Logs/problems.md` that carry this file's name (or say there were none), "
             "delete this file, and don't launch anything.")


def old_queue_empty(text):
    m = re.search(r"(^## Queue empty[ \t]*\n\n).*\Z", text, re.M | re.S)
    return text[:m.start()] + m.group(1) + OLD_EMPTY + "\n" if m else None


# (label, check that must fire, mutated template)
mutations = [
    ("first-TODO selection restored", "table-todo-after-blocked-is-not-picked",
     sub_line(template, "1. **Pick your part.**", OLD_PICK)),
    ("no-TODO deletion restored", "delete-all-blocked-keeps-file-and-launches-nothing",
     old_queue_empty(template)),
    ("no-TODO deletion restored (wording)", "empty-only-when-every-row-done", old_queue_empty(template)),
    ("only BLOCKED stops, other statuses passed over", "table-unrecognised-status-fails-closed",
     swap(template, STOP_ALL, STOP_BLOCKED_ONLY)),
    ("stop rule removed from the pick step", "pick-any-other-status-stops",
     swap(template, STOP_ALL, "Anything else \u2192 use your judgement")),
    ("mirror closed while a row is not DONE", "empty-not-done-branch-keeps-file-and-mirror",
     swap(template, "keep this file and the mirror open.", "close the mirror list and keep this file.")),
    ("deletion moved out of the all-DONE branch", "empty-all-done-closes-mirror-finishes-deletes",
     swap(template, "delete this file, and don't launch anything.", "and don't launch anything.")),
    ("status read as the whole cell", "table-status-is-the-leading-word-of-a-live-cell",
     swap(template, LEADING_WORD, "A status is its whole cell")),
    ("pick stop allowed to change a row", "pick-stop-changes-no-row",
     swap(template, "change no row", "mark the row `BLOCKED`")),
    ("pick stop allowed to launch", "pick-stop-launches-nothing",
     swap(template, "don't start a session", "start the next session")),
    ("pick stop routed to If you have to stop", "pick-stop-is-not-if-you-have-to-stop",
     swap(template, 'This is not "If you have to stop"', 'Go to "If you have to stop"')),
    ("queue restarts without the user", "resume-only-on-user-resolution",
     swap(template, "Only the user's resolution", "Any session's judgement")),
    ("header note says delete when empty", "header-note-delete-only-when-all-done",
     swap(template, "delete it only when every row is `DONE`", "delete it when the queue is empty")),
    ("strictly-one-part rule removed", "parts-strictly-one-at-a-time",
     swap(template, "- Strictly one part at a time.", "- Parts may run side by side.")),
    ("Queue empty heading missing", "heading-queue-empty",
     swap(template, "\n## Queue empty\n", "\n### Queue empty\n")),
]

for label, expected, mutated in mutations:
    if mutated is None or mutated == template:
        bad += 1
        print("FAIL: broken copy not built (anchor text missing): " + label)
        continue
    got = failures(mutated)
    if expected in got:
        print("PASS: broken copy rejected by " + expected + ": " + label)
    else:
        bad += 1
        print("FAIL: broken copy not rejected by " + expected + ": " + label)

sys.exit(1 if bad else 0)
PY

cat > "$T/handoff_sop.py" <<'PY'
import re
import sys

with open(sys.argv[1], encoding="utf-8") as fh:
    sop = fh.read()


def section(text, heading):
    """Body of a '## heading' section, or None when the heading is missing."""
    m = re.search(r"^## " + re.escape(heading) + r"[ \t]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    return m.group(1) if m else None


def table_rows(body):
    """[(moment, owner, action)] for each data row of the first Markdown table."""
    rows = []
    for line in body.splitlines():
        if not line.startswith("|") or set(line) <= set("|-: "):
            continue
        cells = [c.strip() for c in line.strip().strip("|").split("|")]
        if len(cells) == 3 and cells[0] != "Moment":
            rows.append(tuple(cells))
    return rows


def row(rows, moment):
    hits = [r for r in rows if r[0] == moment]
    return hits[0] if len(hits) == 1 else None


def numbered(body, n):
    for line in body.splitlines():
        if line.startswith("%d. " % n):
            return line
    return None


ROUTED = "Full-pipeline work flagged, review row named"
DECLARED = "Deliverable declared done by team member"
HANDED = "Output handed back to user"
CONFIRMED = "Handoff confirmed"

APPLICABLE = "each checkpoint that applied"
B_ALWAYS = "Confirms Checkpoint B was run"
QA_PASS = "a QA **PASS** where the QA Gate applies"
NOT_CLOSED_YET = "Does not close the task"
STAYS_OPEN = "FLAGGED, BLOCKED or pending QA keeps it open"
HANDOFF = "confirms the handoff actually happened"
TRIGGER_NEW = "closure claimed without the evidence the task required"
TRIGGER_FAILED = "or the handoff itself failed"
TRIGGER_OLD = "Checkpoint B not run before"
NOT_A_FAILURE = "A checkpoint that did not apply is not a failure"
NO_ESCALATION = "alone keeps the task open without escalating"
ROW_RULE = "\u00a7 When to run a checkpoint"
NO_CLIENT_B = "then the QA Gate, with no Checkpoint B"


def policy(text):
    """The closure and escalation rules as this copy of the SOP words them."""
    split = section(text, "Detailed Split") or ""
    rows = table_rows(split)
    declared = row(rows, DECLARED) or ("", "", "")
    handed = row(rows, HANDED) or ("", "", "")
    confirmed = row(rows, CONFIRMED)
    trigger = numbered(section(text, "Escalation Triggers") or "", 3) or ""
    if APPLICABLE in declared[2]:
        checkpoints = "applicable"
    elif B_ALWAYS in declared[2]:
        checkpoints = "b-always"
    else:
        checkpoints = "unknown"
    return {
        "client_b": "none" if NO_CLIENT_B in (row(rows, ROUTED) or ("", "", ""))[2] else "unknown",
        "checkpoints": checkpoints,
        "qa_pass": QA_PASS in declared[2] and STAYS_OPEN in declared[2],
        "closes_at_declaration": "closes the task" in declared[2] and NOT_CLOSED_YET not in declared[2],
        "handoff_confirmed_first": HANDOFF in handed[2]
        and confirmed is not None and "closes the task" in confirmed[2],
        "trigger": "missing-evidence-or-failed-handoff"
        if (TRIGGER_NEW in trigger and TRIGGER_FAILED in trigger and NO_ESCALATION in trigger)
        else ("b-absent" if TRIGGER_OLD in trigger else "unknown"),
    }


def decide(case, pol):
    """(task closes, PM escalates) for this case under pol; None when the wording is unknown."""
    if pol["checkpoints"] == "unknown" or pol["trigger"] == "unknown":
        return None
    if pol["checkpoints"] == "applicable":
        checkpoints_ok = ((not case["a_applies"] or case["a_ran"])
                          and (not case["b_applies"] or case["b_ran"]))
    else:
        checkpoints_ok = case["b_ran"]
    qa_ok = (not case["qa_applies"] or case["qa"] == "PASS") if pol["qa_pass"] else True
    evidence_ok = checkpoints_ok and qa_ok
    if pol["closes_at_declaration"]:
        closes = evidence_ok
    elif pol["handoff_confirmed_first"]:
        closes = evidence_ok and case["handoff"] == "confirmed"
    else:
        return None
    if pol["trigger"] == "b-absent":
        escalates = not case["b_ran"]
    else:
        escalates = (case["closure_claimed"] and not evidence_ok) or case["handoff"] == "failed"
    return (closes, escalates)


def row_allowed(case, pol):
    """Whether the Orchestrator may name this mix of reviews; None when the wording is unknown."""
    if pol["client_b"] == "unknown":
        return None
    return not (case["qa_applies"] and case["b_applies"])


def case(**kw):
    """A handoff; the default is risky client work: Checkpoint A, the QA Gate, no Checkpoint B."""
    base = {"a_applies": True, "a_ran": True, "b_applies": False, "b_ran": False,
            "qa_applies": True, "qa": "PASS", "handoff": "confirmed", "closure_claimed": False}
    base.update(kw)
    return base


RISKY_NOT_CLIENT = {"b_applies": True, "b_ran": True, "qa_applies": False, "qa": None}
NOT_RISKY_NOT_CLIENT = {"a_applies": False, "a_ran": False, "qa_applies": False, "qa": None}


# (name, case, expected (task closes, PM escalates))
CASES = [
    ("client-a-and-qa-no-b-closes-and-does-not-escalate", case(), (True, False)),
    ("risky-non-client-a-and-b-no-qa-closes", case(**RISKY_NOT_CLIENT), (True, False)),
    ("not-risky-no-checkpoint-closes", case(**NOT_RISKY_NOT_CLIENT), (True, False)),
    ("non-deliverable-single-checkpoint-closes",
     case(qa_applies=False, qa=None), (True, False)),
    ("missing-required-b-stays-open-and-escalates",
     case(b_applies=True, qa_applies=False, qa=None, closure_claimed=True), (False, True)),
    ("pending-qa-stays-open-without-escalating", case(qa="pending"), (False, False)),
    ("flagged-qa-stays-open-without-escalating", case(qa="FLAGGED"), (False, False)),
    ("blocked-qa-stays-open-without-escalating", case(qa="BLOCKED"), (False, False)),
    ("closure-claimed-on-pending-qa-escalates",
     case(qa="pending", closure_claimed=True), (False, True)),
    ("unconfirmed-handoff-stays-open", case(handoff="not yet"), (False, False)),
    ("failed-handoff-stays-open-and-escalates", case(handoff="failed"), (False, True)),
]

# (name, case, expected: the Orchestrator may name this mix of reviews)
ROW_CASES = [
    ("client-a-and-qa-no-b", case(), True),
    ("risky-non-client-a-and-b", case(**RISKY_NOT_CLIENT), True),
    ("not-risky-no-review", case(**NOT_RISKY_NOT_CLIENT), True),
    ("a-b-and-qa-on-one-job-rejected", case(b_applies=True, b_ran=True), False),
]


def failures(text):
    """Names of the checks this copy of the SOP fails."""
    out = []

    def check(name, ok):
        if not ok:
            out.append(name)

    split = section(text, "Detailed Split")
    triggers = section(text, "Escalation Triggers")
    check("heading-detailed-split", split is not None)
    check("heading-escalation-triggers", triggers is not None)
    if split is None or triggers is None:
        return out
    rows = table_rows(split)
    declared, handed, confirmed = row(rows, DECLARED), row(rows, HANDED), row(rows, CONFIRMED)
    check("row-declared-done-present", declared is not None)
    check("row-handed-back-present", handed is not None)
    check("row-handoff-confirmed-present", confirmed is not None)
    declared = declared or ("", "", "")
    handed = handed or ("", "", "")
    confirmed = confirmed or ("", "", "")
    trigger = numbered(triggers, 3) or ""
    moments = [r[0] for r in rows]

    # Routing: the Orchestrator names the review row; client work has no Checkpoint B.
    routed = row(rows, ROUTED)
    check("row-review-row-named-present", routed is not None)
    routed = routed or ("", "", "")
    check("routing-owner-is-orchestrator", routed[1] == "@{Orchestrator}")
    check("routing-cites-the-review-rule",
          "(Advisor%20Checkpoints%20SOP.md) " + ROW_RULE in routed[2])
    check("routing-client-work-has-no-checkpoint-b", NO_CLIENT_B in routed[2])
    check("routing-retires-checkpoint-eligible", "checkpoint-eligible" not in text.lower())

    # Readiness: the PM records evidence; applicability, not a universal B or QA.
    check("readiness-owner-is-pm", declared[1] == "@{ProjectManager}")
    check("readiness-records-applicable-checkpoints", APPLICABLE in declared[2] and B_ALWAYS not in text)
    check("readiness-records-authorised-exception", "any authorised exception" in declared[2])
    check("readiness-requires-qa-pass-where-gate-applies", QA_PASS in declared[2])
    check("readiness-against-final-output", "against the final output" in declared[2])
    check("readiness-does-not-close", NOT_CLOSED_YET in declared[2])
    check("readiness-flagged-blocked-pending-stay-open", STAYS_OPEN in declared[2])
    check("readiness-links-advisor-checkpoints-sop",
          "(Advisor%20Checkpoints%20SOP.md)" in declared[2])
    check("readiness-cites-eligibility-and-exceptions",
          "\u00a7 When to run a checkpoint and \u00a7 The two checkpoints" in declared[2])
    check("readiness-links-qa-gate-sop", "(QA%20Gate%20SOP.md)" in declared[2])

    # Handoff: the Orchestrator confirms it happened and still announces.
    check("handoff-owner-is-orchestrator", handed[1] == "@{Orchestrator}")
    check("handoff-confirmed-by-orchestrator", HANDOFF in handed[2])
    check("handoff-names-deliverables-move", "`03 Deliverables/`" in handed[2])
    check("handoff-links-qa-gate-verdicts",
          "(QA%20Gate%20SOP.md) \u00a7 Verdicts allows only on a PASS" in handed[2])
    check("handoff-still-announces-completion", "announces completion to user" in handed[2])
    check("handoff-row-writes-no-tracker", "tracker.md" not in handed[2])

    # Tracking closure: a separate PM row, after the handoff.
    check("closure-owner-is-pm", confirmed[1] == "@{ProjectManager}")
    check("closure-recorded-by-pm", "closes the task" in confirmed[2])
    check("closure-order-declared-handed-confirmed",
          DECLARED in moments and HANDED in moments and CONFIRMED in moments
          and moments.index(DECLARED) < moments.index(HANDED) < moments.index(CONFIRMED))

    # Escalation trigger 3: missing required evidence or a failed handoff.
    check("trigger-3-is-handoff-failure", trigger.startswith("3. **Handoff failure**"))
    check("trigger-missing-required-evidence", TRIGGER_NEW in trigger and TRIGGER_FAILED in trigger)
    check("trigger-not-absent-b-alone", TRIGGER_OLD not in text and NOT_A_FAILURE in trigger)
    check("trigger-open-work-does-not-escalate", NO_ESCALATION in trigger)

    # Boundaries the change must leave alone.
    check("orchestrator-does-not-track", "Track task status or progress in `tracker.md`" in text)
    check("pm-makes-no-qa-decisions", "- Make QA or compliance decisions" in text)
    check("pm-does-not-re-route", "- Re-route tasks (only @{Orchestrator} routes)" in text)

    # The rules as worded, run over synthetic handoffs.
    pol = policy(text)
    for name, c, expected in CASES:
        check("case-" + name, decide(c, pol) == expected)
    for name, c, expected in ROW_CASES:
        check("review-row-" + name, row_allowed(c, pol) is expected)
    return out


bad = 0
real = failures(sop)
if real:
    bad += 1
    for name in real:
        print("FAIL: real handoff SOP: " + name)
else:
    print("PASS: real handoff SOP meets the delivery-closure contract (%d handoff cases)" % len(CASES))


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


def move_before(text, prefix, before_prefix):
    """Move the one line that starts with prefix to just before the one that starts with before_prefix."""
    lines = text.split("\n")
    src = [i for i, line in enumerate(lines) if line.startswith(prefix)]
    if len(src) != 1:
        return None
    moved = lines.pop(src[0])
    dst = [i for i, line in enumerate(lines) if line.startswith(before_prefix)]
    if len(dst) != 1:
        return None
    lines.insert(dst[0], moved)
    return "\n".join(lines)


OLD_DECLARED = ("| Deliverable declared done by team member | @{ProjectManager} | "
                "Confirms Checkpoint B was run; closes the task |")
OLD_TRIGGER = '3. **Handoff failure** — Checkpoint B not run before "done" declared'

# (label, check that must fire, mutated SOP)
mutations = [
    ("unconditional closure restored", "case-client-a-and-qa-no-b-closes-and-does-not-escalate",
     sub_line(sop, "| " + DECLARED, OLD_DECLARED)),
    ("escalation on omitted B restored", "case-client-a-and-qa-no-b-closes-and-does-not-escalate",
     sub_line(sop, "3. **Handoff failure**", OLD_TRIGGER)),
    ("QA PASS requirement removed", "case-flagged-qa-stays-open-without-escalating",
     swap(sop, QA_PASS, "a QA verdict")),
    ("FLAGGED and BLOCKED allowed to close", "readiness-flagged-blocked-pending-stay-open",
     swap(sop, STAYS_OPEN, "FLAGGED or BLOCKED work may close with a note")),
    ("authorised exception dropped", "readiness-records-authorised-exception",
     swap(sop, "any authorised exception", "any note")),
    ("PM closes at declaration", "readiness-does-not-close",
     swap(sop, NOT_CLOSED_YET, "Closes the task")),
    ("handoff confirmation removed", "case-client-a-and-qa-no-b-closes-and-does-not-escalate",
     swap(sop, HANDOFF, "assumes the handoff happened")),
    ("completion no longer announced", "handoff-still-announces-completion",
     swap(sop, "announces completion to user", "stays silent")),
    ("Orchestrator given the tracker", "closure-owner-is-pm",
     sub_line(sop, "| " + CONFIRMED,
              "| Handoff confirmed | @{Orchestrator} | Records closure in `tracker.md`; closes the task |")),
    ("closure row removed", "row-handoff-confirmed-present",
     sub_line(sop, "| " + CONFIRMED, "| Something else | @{ProjectManager} | Nothing |")),
    ("open work made to escalate", "trigger-open-work-does-not-escalate",
     swap(sop, NO_ESCALATION, "is escalated at once")),
    ("failed handoff dropped from the trigger", "case-failed-handoff-stays-open-and-escalates",
     swap(sop, TRIGGER_FAILED, "or nothing else")),
    ("Advisor Checkpoints link replaced by restated rules", "readiness-links-advisor-checkpoints-sop",
     swap(sop, APPLICABLE + " ([Advisor Checkpoints SOP](Advisor%20Checkpoints%20SOP.md)",
          APPLICABLE + " ([Advisor Checkpoints SOP](#)")),
    ("QA Gate link removed", "readiness-links-qa-gate-sop",
     swap(sop, "[QA Gate SOP](QA%20Gate%20SOP.md) § When the QA Gate runs", "the QA rules")),
    ("closure row moved ahead of the handoff", "closure-order-declared-handed-confirmed",
     move_before(sop, "| " + CONFIRMED, "| " + HANDED)),
    ("Orchestrator row made to write the tracker", "handoff-row-writes-no-tracker",
     swap(sop, "announces completion to user |", "announces completion to user and updates `tracker.md` |")),
    ("exceptions section dropped from the checkpoint citation", "readiness-cites-eligibility-and-exceptions",
     swap(sop, " and \u00a7 The two checkpoints", "")),
    ("Deliverables move no longer tied to a PASS", "handoff-links-qa-gate-verdicts",
     swap(sop, "\u00a7 Verdicts allows only on a PASS", "\u00a7 Verdicts")),
    ("pending QA no longer 'alone'", "trigger-open-work-does-not-escalate",
     swap(sop, "BLOCKED alone keeps", "BLOCKED keeps")),
    ("client work given a Checkpoint B", "review-row-a-b-and-qa-on-one-job-rejected",
     swap(sop, NO_CLIENT_B, "then Checkpoint B and the QA Gate")),
    ("review row no longer named at routing", "row-review-row-named-present",
     sub_line(sop, "| " + ROUTED, "| Something else | @{Orchestrator} | Nothing |")),
    ("review rule restated without its citation", "routing-cites-the-review-rule",
     swap(sop, "(Advisor%20Checkpoints%20SOP.md) " + ROW_RULE + ")", "(#))")),
    ("checkpoint-eligible flag restored", "routing-retires-checkpoint-eligible",
     swap(sop, "| " + ROUTED + " |", "| Checkpoint-eligible flag set |")),
    ("Detailed Split heading missing", "heading-detailed-split",
     swap(sop, "\n## Detailed Split\n", "\n### Detailed Split\n")),
]

for label, expected, mutated in mutations:
    if mutated is None or mutated == sop:
        bad += 1
        print("FAIL: broken copy not built (anchor text missing): " + label)
        continue
    got = failures(mutated)
    if expected in got:
        print("PASS: broken copy rejected by " + expected + ": " + label)
    else:
        bad += 1
        print("FAIL: broken copy not rejected by " + expected + ": " + label)

sys.exit(1 if bad else 0)
PY

cat > "$T/diagnostics_266.py" <<'PY'
import re
import sys

with open(sys.argv[1], encoding="utf-8") as fh:
    template = fh.read()
with open(sys.argv[2], encoding="utf-8") as fh:
    sop = fh.read()

COMMENT = re.compile(r"<!--.*?-->", re.S)


def section(text, heading):
    """Body of a '## heading' section, or None when the heading is missing."""
    m = re.search(r"^## " + re.escape(heading) + r"[ \t]*\n(.*?)(?=^## |\Z)", text, re.M | re.S)
    return m.group(1) if m else None


def sop_block(text):
    """Long unattended runs item 6 plus any lines under it, up to item 7 or the next heading."""
    body = section(text, "Long unattended runs")
    if body is None:
        return None
    lines = body.split("\n")
    start = [i for i, line in enumerate(lines) if line.startswith("6. ")]
    if len(start) != 1:
        return None
    out = [lines[start[0]]]
    for line in lines[start[0] + 1:]:
        if re.match(r"\d+\. |#", line):
            break
        out.append(line)
    return "\n".join(out)


def rule_block(text, kind):
    """Where the rule must sit: Reporting problems (template) or item 6 (SOP)."""
    return section(text, "Reporting problems") if kind == "template" else sop_block(text)


def norm(text):
    """Prose as a reader sees it: comments dropped, emphasis and code marks dropped, lower case."""
    t = COMMENT.sub(" ", text).replace("’", "'").replace("*", "").replace("`", "")
    return re.sub(r"\s+", " ", t).strip().lower()


def sentences(n):
    return [s for s in re.split(r"(?<=[.;!?])\s+", n) if s]


def has(pattern):
    return lambda n, ss: re.search(pattern, n) is not None


def lacks(pattern):
    return lambda n, ss: re.search(pattern, n) is None


def one_sentence(*patterns):
    return lambda n, ss: any(all(re.search(p, s) for p in patterns) for s in ss)


# The rule's elements, matched on meaning-bearing words so the prose can be reworded.
ELEMENTS = [
    ("rule-applies-before-recording-mirroring-quoting",
     one_sentence(r"\bbefore\b", r"record|\blog", r"mirror", r"quot")),
    ("rule-names-orchestrator-as-remover",
     has(r"orchestrator[^.;]{0,80}?(remov|strip|redact|sanitis|takes? out)")),
    ("rule-claims-no-automatic-enforcement", lacks(r"\bhooks?\b|automatic|enforce")),
    ("rule-removes-credentials", has(r"credential")),
    ("rule-removes-authorisation-headers", has(r"authori[sz]ation headers?")),
    ("rule-removes-sensitive-url-components",
     has(r"url (component|part|parameter|quer|token|credential)|query strings?|(components|parts) of (a |the )?urls?")),
    ("rule-removes-private-payloads", has(r"private[^.;]{0,30}payload")),
    ("rule-removes-structured-fields", has(r"structured fields?|fields? (of|in) structured")),
    ("rule-removes-multiline-payloads", has(r"multi-?line")),
    ("rule-says-what-is-kept", has(r"\b(keep|keeps|retain|retains)\b")),
    ("rule-keeps-operation", has(r"\boperation\b")),
    ("rule-keeps-error-class", has(r"error class|class of (the )?error|error type")),
    ("rule-keeps-status-code", has(r"status code")),
    ("rule-keeps-remediation-context", has(r"remediation|recovery|how to fix")),
    ("rule-keeps-repo-relative-path", has(r"repo(sitory)?-relative path")),
    ("rule-keeps-tool-name", has(r"tool name|name of the tool|tool's name")),
    ("rule-marks-removed-values", has(r"\[removed\]")),
    ("rule-summary-fallback-without-quoting",
     one_sentence(r"uncertain|unsure|not sure|can't tell|cannot tell|in doubt|unclear",
                  r"summar", r"without quoting|n't quote|not quote|no quot")),
]

# Each route must be named in a sentence that also carries the rule
# (a word such as sanitise, remove, rule or applies). Placeholders such as
# <queue file name, or "no queue"> in the record format do not count.
SCOPE = r"sanitis|remov|redact|\brule\b|appl(y|ies)"
ROUTES = [
    ("route-problems-log-line", r"problems\.md"),
    ("route-stop-message-to-user",
     r"(message|tell|telling|report)[^.;]{0,50}\bstop|\bstop(s|ping|ped)?\b[^.;]{0,50}(message|tell|telling)"),
    ("route-blocked-reasons", r"blocked[^.;]{0,30}reason"),
    ("route-persona-hand-backs", r"hand-?backs?"),
    ("route-no-queue-reports", r"no[- ]queue"),
    ("route-replayed-problem-lines", r"replay|at completion|on completion|queue is finished|queue empty"),
]

HIDDEN_EXACT = r"exact (error )?text|verbatim|unsanitised|unredacted|raw error"


def elements(block):
    """Names of the rule elements and routes this block carries."""
    n = norm(block)
    ss = sentences(n)
    routed = sentences(norm(re.sub(r"<[^<>\n]*>", " ", COMMENT.sub(" ", block))))
    got = set(name for name, test in ELEMENTS if test(n, ss))
    got |= set(name for name, pat in ROUTES
               if any(re.search(SCOPE, s) and re.search(pat, s) for s in routed))
    return got


ALL_ELEMENTS = [name for name, _ in ELEMENTS] + [name for name, _ in ROUTES]


def doc_failures(text, kind, check):
    """Checks for one document; returns its element set, or None when the rule's home is missing."""
    whole = norm(text)
    comments = " ".join(COMMENT.findall(text)).lower()
    check("no-exact-error-text", "exact error text" not in whole)
    check("no-quote-with-the-exact-text", "with the exact text" not in whole)
    check("no-exact-text-in-hidden-comment", re.search(HIDDEN_EXACT, comments) is None)

    if kind == "template":
        report = section(text, "Reporting problems")
        stop = section(text, "If you have to stop")
        empty = section(text, "Queue empty")
        check("heading-reporting-problems", report is not None)
        check("heading-if-you-have-to-stop", stop is not None)
        check("heading-queue-empty", empty is not None)
        if report is None or stop is None or empty is None:
            return None
        check("stop-section-points-to-reporting-problems", "reporting problems" in norm(stop))
        check("queue-empty-points-to-reporting-problems", "reporting problems" in norm(empty))
        rest = norm(text.replace(report, "", 1))
        check("template-rule-stated-once-under-reporting-problems",
              "[removed]" not in rest and "credential" not in rest)
        block = report
    else:
        body = section(text, "Long unattended runs")
        check("heading-long-unattended-runs", body is not None)
        block = sop_block(text)
        check("item-6-log-broken-surroundings",
              block is not None and block.startswith("6. **Log broken surroundings.**"))
        if block is None:
            return None
        check("sop-orchestrator-only-writer", "personas don't write to the file" in norm(block))

    n = norm(block)
    check("record-format-kept",
          "- dd/mm/yyyy hh:mm |" in n and "<what broke" in n and "continued:" in n and "stopped:" in n)
    check("continued-versus-stopped-kept",
          "carry on when" in n and ("stop when" in n or "log and stop" in n))
    got = elements(block)
    for name in ALL_ELEMENTS:
        check(name, name in got)
    return got


def failures(tpl, sp):
    """Names of the checks these copies fail, prefixed template:, sop: or both:."""
    out = []

    def checker(prefix):
        def check(name, ok):
            if not ok:
                out.append(prefix + name)
        return check

    t_got = doc_failures(tpl, "template", checker("template:"))
    s_got = doc_failures(sp, "sop", checker("sop:"))
    if t_got is not None and s_got is not None:
        checker("both:")("element-parity", t_got == s_got)
    return out


# A synthetic pair that meets the contract. It keeps the broken copies
# running while the real documents do not yet pass. It is a fixture, not a
# model of the rule: the checks above read it exactly as they read the real
# documents.
RULE = ("Before you record, mirror or quote any diagnostic, sanitise it. "
        "The Orchestrator removes credentials, authorisation headers, sensitive URL components such as "
        "query strings, values in structured fields, private payloads and multiline payloads, and writes "
        "`[removed]` where each value was. It keeps the operation, the error class, the status code, the "
        "repo-relative path, the tool name and the remediation context. When it is unsure whether a value "
        "can be separated safely, it summarises the problem without quoting the original. The rule applies "
        "to the `Vault/Logs/problems.md` line, the message to the user when a session stops, `BLOCKED` "
        "reasons, persona hand-backs, no-queue reports and the problem lines replayed at completion.")

SYN_TEMPLATE = (
    "# Queue: synthetic\n\n"
    "## Reporting problems\n\n"
    "Nobody is watching this session, so a line in `Vault/Logs/problems.md` (git-ignored) is how the "
    "user finds out. Add one line per problem:\n\n"
    "`- DD/MM/YYYY HH:MM | <this file's name> | <part> | <what broke, sanitised> | "
    "continued: <what you did>` or `stopped: <why>`\n\n"
    + RULE + "\n\n"
    "Log and carry on when the part can still be finished correctly without the broken thing. "
    "Log and stop (\"If you have to stop\") when it can't.\n\n"
    "## If you have to stop\n\n"
    "- Don't improvise. Tell the user plainly what stopped, sanitised as in \"Reporting problems\", and "
    "what you need from them. Mark the part's row `BLOCKED <DD/MM/YYYY> — <reason>`.\n\n"
    "## Queue empty\n\n"
    "Every row is `DONE`: show the lines in `Vault/Logs/problems.md` that carry this file's name, "
    "sanitised as in \"Reporting problems\" (or say there were none), delete this file, and don't "
    "launch anything.\n")

SYN_SOP = (
    "## Long unattended runs\n\n"
    "5. **Wait for running work.** If a background command is still running, the task is not done.\n"
    "6. **Log broken surroundings.** When unattended work hits a problem in its surroundings, the "
    "Orchestrator adds one line to `Vault/Logs/problems.md` (git-ignored): `- DD/MM/YYYY HH:MM | "
    "<queue file name, or \"no queue\"> | <part or session> | <what broke, sanitised> | continued: "
    "<what was done>` or `stopped: <why>`. Carry on when the work can still be finished correctly "
    "without the broken thing; stop when it can't. Personas don't write to the file: the Orchestrator "
    "logs what a hand-back reports.\n"
    "   " + RULE + "\n\n"
    "### Session queues and the 200k soft limit\n\n"
    "Hooks block auto-compaction in that band.\n")


def edit_block(text, kind, change):
    """Apply change to the rule's block only; None when the block or the anchor is missing."""
    block = rule_block(text, kind)
    if block is None or text.count(block) != 1:
        return None
    new = change(block)
    if new is None or new == block:
        return None
    return text.replace(block, new, 1)


def swap(text, old, new):
    """Replace exactly one occurrence; None when the anchor is not there once."""
    return text.replace(old, new, 1) if text.count(old) == 1 else None


def exact_restored(block):
    return swap(block, "<what broke", "<what broke, exact error text")


def hand_backs_dropped(block):
    return re.sub(r"(?i)persona hand-?backs?|hand-?backs?", "", block)


def summary_dropped(block):
    return re.sub(r"(?i)[^.!?\n]*summar[^.!?\n]*[.!?]?", "", block)


def hidden_exact(block):
    return block.rstrip("\n") + "\n<!-- Quote the exact error text here. -->\n\n"


def hook_claimed(block):
    return block.rstrip("\n") + " A hook removes these values automatically.\n\n"


def marker_dropped(block):
    return block.replace("[removed]", "a blank")


def status_dropped(block):
    return re.sub(r"(?i)status code", "", block)


# (label, document to break, check that must fire, change to the rule's block)
MUTATIONS = [
    ("exact-text requirement restored (template)", "template", "template:no-exact-error-text", exact_restored),
    ("exact-text requirement restored (SOP)", "sop", "sop:no-exact-error-text", exact_restored),
    ("persona hand-back route's sanitisation step removed (template)", "template",
     "template:route-persona-hand-backs", hand_backs_dropped),
    ("persona hand-back route's sanitisation step removed (SOP)", "sop",
     "sop:route-persona-hand-backs", hand_backs_dropped),
    ("summary fallback deleted (template)", "template",
     "template:rule-summary-fallback-without-quoting", summary_dropped),
    ("summary fallback deleted (SOP)", "sop", "sop:rule-summary-fallback-without-quoting", summary_dropped),
    ("hidden HTML comment reintroduces exact text (template)", "template",
     "template:no-exact-text-in-hidden-comment", hidden_exact),
    ("hidden HTML comment reintroduces exact text (SOP)", "sop",
     "sop:no-exact-text-in-hidden-comment", hidden_exact),
    ("rule claims a hook enforces it (template)", "template",
     "template:rule-claims-no-automatic-enforcement", hook_claimed),
    ("[removed] marker dropped (SOP)", "sop", "sop:rule-marks-removed-values", marker_dropped),
    ("SOP drops an element the template keeps", "sop", "both:element-parity", status_dropped),
]


def run_mutations(source, tpl, sp, ready):
    """Each broken copy must fail on its named check. Not run is reported as FAIL, never as a pass."""
    bad = 0
    for label, kind, expected, change in MUTATIONS:
        if not ready:
            bad += 1
            print("FAIL: 266 broken copy of the %s not run (it fails the checks above): %s" % (source, label))
            continue
        broken_t = edit_block(tpl, kind, change) if kind == "template" else tpl
        broken_s = edit_block(sp, kind, change) if kind == "sop" else sp
        if broken_t is None or broken_s is None:
            bad += 1
            print("FAIL: 266 broken copy of the %s not built (anchor text missing): %s" % (source, label))
            continue
        if expected in failures(broken_t, broken_s):
            print("PASS: 266 broken copy of the %s rejected by %s: %s" % (source, expected, label))
        else:
            bad += 1
            print("FAIL: 266 broken copy of the %s not rejected by %s: %s" % (source, expected, label))
    return bad


bad = 0
syn = failures(SYN_TEMPLATE, SYN_SOP)
if syn:
    bad += 1
    for name in syn:
        print("FAIL: 266 synthetic fixture: " + name)
else:
    print("PASS: 266 synthetic fixture meets the diagnostics-sanitisation contract")
bad += run_mutations("synthetic fixture", SYN_TEMPLATE, SYN_SOP, not syn)

real = failures(template, sop)
if real:
    bad += 1
    for name in real:
        print("FAIL: 266 real documents: " + name)
else:
    print("PASS: 266 real template and SOP carry the same sanitisation rule (%d elements each)"
          % len(ALL_ELEMENTS))
bad += run_mutations("real documents", template, sop, not real)

sys.exit(1 if bad else 0)
PY

cat > "$T/review_rule.py" <<'PY'
import sys

sop_path, agents_path = sys.argv[1:3]


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


ROW_NONE = "| Not risky, not client work | none | none"
ROW_RISKY = "| Risky, not client work | Checkpoint A | Checkpoint B |"
ROW_CLIENT = "| Client work, risky or not | Checkpoint A, only if risky | QA Gate only — no Checkpoint B |"
CAP = "**A job gets at most two reviews.**"
UNSURE = "Unsure → treat the job as risky."
ONE_EXCEPTION = "**The one exception — hiring.**"
AGENTS_CAP = "At most two reviews per job"
AGENTS_CLIENT = "client work → Checkpoint A only if risky, then the QA Gate, no B"


def failures(sop, agents):
    """Names of the assertions these documents fail."""
    out = []

    def check(name, ok):
        if not ok:
            out.append(name)

    check("rule-states-the-two-review-cap", CAP in sop)
    check("rule-row-not-risky-gets-no-review", ROW_NONE in sop)
    check("rule-row-risky-gets-a-and-b", ROW_RISKY in sop)
    check("rule-row-client-work-gets-qa-and-no-b", ROW_CLIENT in sop)
    check("rule-unsure-means-risky", UNSURE in sop)
    check("rule-has-one-exception-only", ONE_EXCEPTION in sop and "**Exception —" not in sop)
    check("agents-states-the-two-review-cap", AGENTS_CAP in agents)
    check("agents-client-work-has-no-checkpoint-b", AGENTS_CLIENT in agents)
    return out


sop, agents = read(sop_path), read(agents_path)
bad = 0

real = failures(sop, agents)
if real:
    bad += 1
    for name in real:
        print("FAIL: real documents: " + name)
else:
    print("PASS: real documents meet the review-rule contract")


def swap(text, old, new):
    """Replace exactly one occurrence; None when the anchor is not there once."""
    return text.replace(old, new, 1) if text.count(old) == 1 else None


# (label, assertion that must fire, mutated SOP, mutated AGENTS.md)
mutations = [
    ("cap raised to three", "rule-states-the-two-review-cap",
     swap(sop, CAP, "**A job gets at most three reviews.**"), agents),
    ("non-risky work given a checkpoint", "rule-row-not-risky-gets-no-review",
     swap(sop, ROW_NONE, "| Not risky, not client work | Checkpoint A | none"), agents),
    ("risky work loses Checkpoint B", "rule-row-risky-gets-a-and-b",
     swap(sop, ROW_RISKY, "| Risky, not client work | Checkpoint A | none |"), agents),
    ("client work given a Checkpoint B", "rule-row-client-work-gets-qa-and-no-b",
     swap(sop, ROW_CLIENT, "| Client work, risky or not | Checkpoint A, only if risky | Checkpoint B, then the QA Gate |"), agents),
    ("unsure default removed", "rule-unsure-means-risky", swap(sop, UNSURE, ""), agents),
    ("second exception added", "rule-has-one-exception-only",
     swap(sop, ONE_EXCEPTION, "**Exception — a skill:** one checkpoint only.\n\n" + ONE_EXCEPTION), agents),
    ("AGENTS.md cap removed", "agents-states-the-two-review-cap",
     sop, swap(agents, AGENTS_CAP, "Reviews per job vary")),
    ("AGENTS.md gives client work a Checkpoint B", "agents-client-work-has-no-checkpoint-b",
     sop, swap(agents, AGENTS_CLIENT, "client work → Checkpoints A and B, then the QA Gate")),
]

for label, expected, m_sop, m_agents in mutations:
    if m_sop is None or m_agents is None:
        bad += 1
        print("FAIL: broken copy not built (anchor text missing): " + label)
        continue
    if expected in failures(m_sop, m_agents):
        print("PASS: broken copy rejected by " + expected + ": " + label)
    else:
        bad += 1
        print("FAIL: broken copy not rejected by " + expected + ": " + label)

sys.exit(1 if bad else 0)
PY

FAILED=0
python3 "$T/queue_template.py" "$TEMPLATE" || FAILED=1
python3 "$T/handoff_sop.py" "$HANDOFF_SOP" || FAILED=1
python3 "$T/diagnostics_266.py" "$TEMPLATE" "$UNATTENDED_SOP" || FAILED=1
python3 "$T/review_rule.py" "$RULE_SOP" "$AGENTS_MD" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
