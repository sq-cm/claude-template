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
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

TEMPLATE=".claude/skills/queue/queue-template.md"
HANDOFF_SOP="Resources/SOPs/Orchestrator PM Handoff SOP.md"
for f in "$TEMPLATE" "$HANDOFF_SOP"; do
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


def case(**kw):
    base = {"a_applies": True, "a_ran": True, "b_applies": True, "b_ran": True,
            "qa_applies": True, "qa": "PASS", "handoff": "confirmed", "closure_claimed": False}
    base.update(kw)
    return base


# (name, case, expected (task closes, PM escalates))
CASES = [
    ("normal-a-b-pass-handoff-closes", case(), (True, False)),
    ("meta-ads-a-only-closes-and-does-not-escalate",
     case(b_applies=False, b_ran=False), (True, False)),
    ("non-deliverable-single-checkpoint-closes",
     case(b_applies=False, b_ran=False, qa_applies=False, qa=None), (True, False)),
    ("missing-required-b-stays-open-and-escalates",
     case(b_ran=False, closure_claimed=True), (False, True)),
    ("pending-qa-stays-open-without-escalating", case(qa="pending"), (False, False)),
    ("flagged-qa-stays-open-without-escalating", case(qa="FLAGGED"), (False, False)),
    ("blocked-qa-stays-open-without-escalating", case(qa="BLOCKED"), (False, False)),
    ("closure-claimed-on-pending-qa-escalates",
     case(qa="pending", closure_claimed=True), (False, True)),
    ("unconfirmed-handoff-stays-open", case(handoff="not yet"), (False, False)),
    ("failed-handoff-stays-open-and-escalates", case(handoff="failed"), (False, True)),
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
    ("unconditional closure restored", "case-pending-qa-stays-open-without-escalating",
     sub_line(sop, "| " + DECLARED, OLD_DECLARED)),
    ("escalation on omitted B restored", "case-meta-ads-a-only-closes-and-does-not-escalate",
     sub_line(sop, "3. **Handoff failure**", OLD_TRIGGER)),
    ("QA PASS requirement removed", "case-flagged-qa-stays-open-without-escalating",
     swap(sop, QA_PASS, "a QA verdict")),
    ("FLAGGED and BLOCKED allowed to close", "readiness-flagged-blocked-pending-stay-open",
     swap(sop, STAYS_OPEN, "FLAGGED or BLOCKED work may close with a note")),
    ("authorised exception dropped", "readiness-records-authorised-exception",
     swap(sop, "any authorised exception", "any note")),
    ("PM closes at declaration", "readiness-does-not-close",
     swap(sop, NOT_CLOSED_YET, "Closes the task")),
    ("handoff confirmation removed", "case-normal-a-b-pass-handoff-closes",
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
     swap(sop, "(Advisor%20Checkpoints%20SOP.md)", "(#)")),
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

FAILED=0
python3 "$T/queue_template.py" "$TEMPLATE" || FAILED=1
python3 "$T/handoff_sop.py" "$HANDOFF_SOP" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
