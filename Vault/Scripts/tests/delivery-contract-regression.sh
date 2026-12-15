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
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

TEMPLATE=".claude/skills/queue/queue-template.md"
[ -f "$TEMPLATE" ] || { echo "Cannot find $TEMPLATE. Run this from the repo root."; exit 2; }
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

FAILED=0
python3 "$T/queue_template.py" "$TEMPLATE" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
