#!/usr/bin/env bash
# Regression test for the onboarding demo exercises (Resources/Onboarding/Demos/).
# Reads the real demo files, checks the named sections, then checks that
# deliberately broken copies of the same text fail on the check that guards
# them. No handwritten "good" document: every check runs on the real text.
#
# Layout (plans 262, 263, 283 and 288 extend it):
#   - one temp directory $T and one trap;
#   - a shared helper, $T/demo_contract_lib.py (section parsing, mutation
#     helpers, the runner that prints failures by document and section);
#   - one Python file per plan ($T/plan_261.py, ...), each run with the demo
#     file paths as arguments, each adding to the single FAILED accumulator;
#   - a single final exit.
#
# Plan 261: the four client-delivery demos teach "final QA PASS before
# anything moves to 03 Deliverables/". Work is completed in 02 Working/, the
# learner asks the Orchestrator, who dispatches the QA Compliance Reviewer,
# a recorded PASS comes before the move, FLAGGED and BLOCKED both resubmit.
#
# DEMO_CONTRACT_DEMOS overrides the demos folder (default
# Resources/Onboarding/Demos), so the test can be pointed at a copy.
#
# Exit 0 = all checks pass, 1 = a check failed or a demo file is missing,
# 2 = python3 is missing or the script was run from the wrong directory.

set -u

DEMOS="${DEMO_CONTRACT_DEMOS:-Resources/Onboarding/Demos}"
[ -d "$DEMOS" ] || { echo "Cannot find $DEMOS. Run this from the repo root."; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "python3 not found; demo contract was not checked"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/demo-contract-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

cat > "$T/demo_contract_lib.py" <<'PY'
"""Shared helpers for demo-contract-regression.sh. One import per plan file."""
import re

NEGATION = re.compile(r"\b(not|no|never|nothing|without|don't|doesn't|isn't)\b", re.I)
VERDICT = re.compile(r"\b(PASS|FLAGGED|BLOCKED)\b")
RESUBMIT = re.compile(r"re-?submit", re.I)
DISPATCH_WORD = re.compile(r"dispatch", re.I)


def read(path):
    try:
        with open(path, encoding="utf-8") as fh:
            return fh.read()
    except (OSError, UnicodeDecodeError):
        return None


def heading_span(text, level, title_re):
    """(start, end) of the body under the first heading of this level whose
    title matches title_re, up to the next heading of the same or a higher
    level. None when the heading is missing."""
    m = re.search(r"^" + "#" * level + r" (?:" + title_re + r")[ \t]*$", text, re.M)
    if not m:
        return None
    nxt = re.compile(r"^#{1,%d} " % level, re.M).search(text, m.end())
    return (m.end(), nxt.start() if nxt else len(text))


def footer_span(text):
    """(start, end) of the text after the last line that is exactly '---'."""
    hits = [m.end() for m in re.finditer(r"^---[ \t]*$", text, re.M)]
    return (hits[-1], len(text)) if hits else None


def body_of(text, span):
    return None if span is None else text[span[0]:span[1]]


def edit_body(text, span_fn, body_fn):
    """Apply body_fn to one section and splice it back. None when the
    section or body_fn's anchor is missing."""
    span = span_fn(text)
    if span is None:
        return None
    new = body_fn(text[span[0]:span[1]])
    return None if new is None else text[:span[0]] + new + text[span[1]:]


def line_spans(body):
    out, pos = [], 0
    for line in body.split("\n"):
        out.append((pos, line))
        pos += len(line) + 1
    return out


def first_line(body, pred):
    """(offset, line) of the first line matching pred, else (None, None)."""
    for pos, line in line_spans(body):
        if pred(line):
            return pos, line
    return None, None


def is_dispatch(line):
    """The learner asks the Orchestrator, who dispatches the QA Compliance Reviewer."""
    return ("Orchestrator" in line and "QA Compliance Reviewer" in line
            and DISPATCH_WORD.search(line) is not None)


def sentences(text):
    return [s for s in re.split(r"(?<=[.;!?])\s+|\n", text) if s.strip()]


def pass_positions(text):
    return [m.start() for m in re.finditer(r"\bPASS\b", text)]


def resubmit_span(body, verdict):
    """Span of the 're-submit' word that governs the first clause for this
    verdict that has one. A clause runs from the verdict to the next verdict
    on the same line or the end of the line; 'FLAGGED or BLOCKED: ...
    resubmit' shares the second clause. None when no clause resubmits."""
    for pos, line in line_spans(body):
        tokens = list(VERDICT.finditer(line))
        for i, m in enumerate(tokens):
            if m.group(1) != verdict:
                continue
            j = i
            while True:
                end = tokens[j + 1].start() if j + 1 < len(tokens) else len(line)
                clause_start = tokens[j].end()
                hit = RESUBMIT.search(line, clause_start, end)
                if hit:
                    return (pos + hit.start(), pos + hit.end())
                joiner = line[clause_start:end]
                if j + 1 < len(tokens) and re.fullmatch(r"[\s`*_/,]*(?:or|and)?[\s`*_/,]*", joiner):
                    j += 1
                    continue
                break
    return None


def replace_once(text, old, new):
    """Replace the single occurrence of old; None when it is not there exactly once."""
    return text.replace(old, new, 1) if text.count(old) == 1 else None


def replace_first(text, old, new):
    return text.replace(old, new, 1) if old in text else None


def replace_line(body, pred, fn):
    """Replace the first line matching pred with fn(line); None when no line matches."""
    lines = body.split("\n")
    for i, line in enumerate(lines):
        if pred(line):
            lines[i] = fn(line)
            return "\n".join(lines)
    return None


def replace_span(body, span, new):
    return None if span is None else body[:span[0]] + new + body[span[1]:]


class Checks:
    """Collects (name, plain-English message) for every check that fails."""

    def __init__(self):
        self.failed = []

    def __call__(self, name, ok, message):
        if not ok:
            self.failed.append((name, message))


def run_section(doc, section, text, checker, mutants):
    """Run checker on the real text, then on every mutant.
    checker(text) -> list of (name, message). mutants: (label, expected check,
    build(text) -> mutated text or None). Returns the number of failures."""
    bad = 0
    real = checker(text)
    real_names = [n for n, _ in real]
    for name, message in real:
        bad += 1
        print("FAIL  [%s] %s: %s - %s" % (doc, section, name, message))
    if not real:
        print("PASS  [%s] %s: real text meets the contract" % (doc, section))
    for label, expected, build in mutants:
        mutated = build(text)
        if mutated is None:
            bad += 1
            print("FAIL  [%s] %s: broken copy '%s' could not be built - the text it breaks "
                  "is not in the document yet, so %s cannot be proven" % (doc, section, label, expected))
            continue
        if mutated == text:
            bad += 1
            print("FAIL  [%s] %s: broken copy '%s' is identical to the document - the document "
                  "still has the forbidden wording (%s)" % (doc, section, label, expected))
            continue
        if expected in real_names:
            bad += 1
            print("FAIL  [%s] %s: broken copy '%s' proves nothing - the real text already fails %s"
                  % (doc, section, label, expected))
            continue
        got = [n for n, _ in checker(mutated)]
        if expected in got:
            print("PASS  [%s] %s: broken copy '%s' rejected by %s" % (doc, section, label, expected))
        else:
            bad += 1
            print("FAIL  [%s] %s: broken copy '%s' was not caught by %s (it may be satisfied twice "
                  "in the document)" % (doc, section, label, expected))
    return bad


def run_document(doc, path, sections):
    """sections: list of (section label, checker, mutants). Returns failures."""
    print("== %s ==" % doc)
    text = read(path)
    if text is None:
        print("FAIL  [%s] file missing or unreadable at %s" % (doc, path))
        return 1
    return sum(run_section(doc, label, text, checker, mutants) for label, checker, mutants in sections)
PY

cat > "$T/plan_261.py" <<'PY'
"""Plan 261: final QA PASS before anything moves to 03 Deliverables/.
Arguments, in order: NovaStar README, NovaStar tracker, NovaStar calendar,
Meridian README, Meridian ux-audit-draft, Thornwood README, Bloom README."""
import re
import sys

from demo_contract_lib import (
    Checks, NEGATION, body_of, edit_body, first_line, footer_span, heading_span,
    is_dispatch, line_spans, pass_positions, replace_first, replace_line,
    replace_once, replace_span, resubmit_span, run_document, sentences,
)

DELIV = "03 Deliverables/"
WORK = "02 Working/"
QA = "QA Compliance Reviewer"
CB = "Checkpoint B"
DISCRETIONARY = ("not required", "if required", "optional", "if needed", "discretion",
                 "no compliance review", "to confirm if")
QA_TOPIC = re.compile(r"QA|Checkpoint|PASS|review|03 Deliverables/", re.I)
DEST_NAME = re.compile(r"03 Deliverables/([^`*\n]*?\.md)")


def discretionary_lines(body):
    """Lines about QA, checkpoints, review or the move that call any of it optional."""
    return [line for _, line in line_spans(body)
            if QA_TOPIC.search(line) and any(p in line.lower() for p in DISCRETIONARY)]


def dest_ok(body, dest):
    names = DEST_NAME.findall(body)
    return bool(names) and all(n == dest for n in names)


def no_move_before_pass(body):
    passes = pass_positions(body)
    return bool(passes) and all(m.start() > passes[0] for m in re.finditer(re.escape(DELIV), body))


# --- README delivery steps (all four demos) ---------------------------------

def delivery_checker(span_fn, section_name, dest, b_mode):
    """b_mode 'conditional': one clause, 'after any Checkpoint B the Orchestrator
    flags', inside the QA step. b_mode 'after': Thornwood, whose Checkpoint B
    step stays and the QA step follows it."""

    def check(text):
        c = Checks()
        body = body_of(text, span_fn(text))
        if body is None:
            c("section-present", False, "the section '%s' is missing" % section_name)
            return c.failed
        d_pos, d_line = first_line(body, is_dispatch)
        qa_pos = None if d_pos is None else d_pos + d_line.index(QA)
        passes = pass_positions(body)

        c("qa-dispatched-by-orchestrator", d_pos is not None,
          "no line says the learner asks the Orchestrator, who dispatches the QA Compliance "
          "Reviewer (one line must contain 'Orchestrator', 'dispatch' and 'QA Compliance Reviewer')")
        w = body.find(WORK)
        c("completed-in-02-working", w != -1 and (qa_pos is None or w < qa_pos),
          "'02 Working/' must appear before the QA dispatch: the work is finished in 02 Working/ "
          "and reviewed there")
        c("pass-after-qa-dispatch", bool(passes) and qa_pos is not None and passes[0] > qa_pos,
          "'PASS' must appear, and its first mention must come after the QA dispatch line")
        c("pass-is-recorded",
          any(re.search(r"\bPASS\b", s) and re.search(r"record", s, re.I) for s in sentences(body)),
          "no sentence says the PASS is recorded (one sentence must contain 'PASS' and 'record')")
        c("no-move-before-pass", no_move_before_pass(body),
          "every mention of '03 Deliverables/' must come after the first 'PASS'; nothing moves "
          "before a recorded PASS")
        c("flagged-resubmits", resubmit_span(body, "FLAGGED") is not None,
          "'FLAGGED' must be followed in the same clause by 'resubmit' (revise and resubmit)")
        c("blocked-resubmits", resubmit_span(body, "BLOCKED") is not None,
          "'BLOCKED' must be followed in the same clause by 'resubmit' (resolve the blockers and resubmit)")
        c("dest-filename-kept", dest_ok(body, dest),
          "the move must name '03 Deliverables/%s', and no other file under 03 Deliverables/" % dest)
        bad = discretionary_lines(body)
        c("no-discretionary-qa", not bad,
          "QA or the checkpoint is worded as optional; never 'not required', 'if required', "
          "'optional', 'if needed' or 'to confirm if'%s" % (": " + bad[0].strip()[:80] if bad else ""))

        cb_lines = [(p, l) for p, l in line_spans(body) if CB in l]
        if b_mode == "conditional":
            c("checkpoint-b-mentioned-once", len(cb_lines) == 1,
              "'Checkpoint B' must appear on exactly one line (found %d): one conditional clause, "
              "no numbered step of its own" % len(cb_lines))
            ok = False
            if cb_lines:
                p, l = cb_lines[0]
                i = l.index(CB)
                conditional = re.search(r"\b(any|if|where|when|whenever)\b", l[max(0, i - 30):i], re.I)
                after = re.search(r"\bafter\s+(?:any\s+|a\s+|the\s+)?" + CB, l, re.I)
                before_qa = qa_pos is not None and p + i < qa_pos
                ok = is_dispatch(l) and bool(conditional) and (before_qa or bool(after))
            c("checkpoint-b-conditional-before-qa", ok,
              "the 'Checkpoint B' mention must sit on the QA dispatch line as a condition that "
              "comes first (e.g. after any Checkpoint B the Orchestrator flags): a word 'any', "
              "'if', 'when' or 'where' just before it, and either 'after ... Checkpoint B' or "
              "Checkpoint B written before 'QA Compliance Reviewer'")
        else:
            ok = False
            for p, l in cb_lines:
                i = l.index(CB)
                after = re.search(r"\bafter\s+(?:any\s+|a\s+|the\s+)?" + CB, l, re.I)
                if qa_pos is not None and (p + i < qa_pos or (after and is_dispatch(l))):
                    ok = True
            c("checkpoint-b-before-qa", ok,
              "the Deliver step must say QA follows Checkpoint B: 'Checkpoint B' written before "
              "'QA Compliance Reviewer' on the dispatch line or earlier in the step, or 'after "
              "Checkpoint B' on the dispatch line")
        return c.failed

    return check


def readme_mutants(span_fn, dest, b_mode):
    def sec(fn):
        return lambda text: edit_body(text, span_fn, fn)

    def move_dest_before_dispatch(body):
        return replace_line(body, is_dispatch,
                            lambda l: "- Move the finished work to `" + DELIV + dest + "`\n" + l)

    def drop_record(body):
        for s in sentences(body):
            if re.search(r"\bPASS\b", s) and re.search(r"record", s, re.I):
                return replace_once(body, s, re.sub(r"(?i)record\w*", "heard", s)) if body.count(s) == 1 else None
        return None

    out = [
        ("move before PASS", "no-move-before-pass", sec(move_dest_before_dispatch)),
        ("discretionary QA restored", "no-discretionary-qa",
         sec(lambda b: replace_line(b, is_dispatch, lambda l: l.replace(QA, QA + " (optional, if required)", 1)))),
        ("FLAGGED without resubmission", "flagged-resubmits",
         sec(lambda b: replace_span(b, resubmit_span(b, "FLAGGED"), "carry on"))),
        ("BLOCKED without resubmission", "blocked-resubmits",
         sec(lambda b: replace_span(b, resubmit_span(b, "BLOCKED"), "carry on"))),
        ("destination filename changed", "dest-filename-kept",
         sec(lambda b: replace_first(b, DELIV + dest, DELIV + dest[:-3] + " (final).md"))),
        ("PASS not recorded", "pass-is-recorded", sec(drop_record)),
        ("learner asks the reviewer directly", "qa-dispatched-by-orchestrator",
         sec(lambda b: replace_line(b, is_dispatch, lambda l: l.replace("Orchestrator", "team"))))
    ]
    if b_mode == "conditional":
        out += [
            ("Checkpoint B made a numbered step", "checkpoint-b-mentioned-once",
             sec(lambda b: replace_line(b, is_dispatch, lambda l: "- Run " + CB + " with the Senior Adviser\n" + l))),
            ("Checkpoint B called not required", "no-discretionary-qa",
             sec(lambda b: replace_once(b, CB, CB + " (not required)"))),
        ]
    else:
        out += [
            ("Checkpoint B dropped from the Deliver step", "checkpoint-b-before-qa",
             sec(lambda b: b.replace(CB, "the draft") if CB in b else None)),
        ]
    return out


def readme_sections(dest, b_mode, span_fn, section_name):
    return [(section_name, delivery_checker(span_fn, section_name, dest, b_mode),
             readme_mutants(span_fn, dest, b_mode))]


def completion_span(text):
    return heading_span(text, 2, r"What you need to complete")


def thornwood_deliver_span(text):
    return heading_span(text, 3, r".*\bDeliver\b.*")


# --- NovaStar tracker ------------------------------------------------------

TRACKER_DATE = "2026-01-14"
PENDING = re.compile("⏳|not started|pending", re.I)
NOT_PENDING = re.compile("✅|complete|\\bPASS\\b|FLAGGED|BLOCKED|in progress|\U0001f504", re.I)


def pipeline_span(text):
    return heading_span(text, 2, r"Pipeline Overview")


def table(body):
    rows = [(i, l) for i, l in enumerate(body.split("\n")) if l.strip().startswith("|")]
    if len(rows) < 3:
        return None, []
    def cells(l):
        return [x.strip() for x in l.strip().strip("|").split("|")]
    header = cells(rows[0][1])
    return header, [(i, l, cells(l)) for i, l, in rows[2:]]


def col(header, row, name):
    return row[header.index(name)] if name in header and header.index(name) < len(row) else ""


def is_pending(cell):
    return bool(PENDING.search(cell)) and not NOT_PENDING.search(cell.replace("Not started", "").replace("not started", ""))


def pipeline_rows(body):
    header, rows = table(body)
    if header is None or "Stage" not in header:
        return None, [], [], []
    move = [r for r in rows if "Deliverables" in col(header, r[2], "Stage")]
    qa = [r for r in rows if "QA" in col(header, r[2], "Stage") and r not in move]
    return header, rows, move, qa


def check_pipeline(text):
    c = Checks()
    body = body_of(text, pipeline_span(text))
    header, rows, move, qa = (None, [], [], []) if body is None else pipeline_rows(body)
    if header is None:
        c("section-present", False, "the '## Pipeline Overview' table (with a 'Stage' column) is missing")
        return c.failed
    c("tracker-one-move-row", len(move) == 1,
      "exactly one row whose Stage mentions 'Deliverables' (the existing Move to Deliverables row, "
      "amended, not duplicated); found %d" % len(move))
    c("tracker-one-qa-row", len(qa) == 1,
      "exactly one final-QA row (Stage cell contains 'QA'); found %d" % len(qa))
    m = move[0] if len(move) == 1 else None
    q = qa[0] if len(qa) == 1 else None
    above = m is not None and q is not None and rows.index(q) == rows.index(m) - 1
    c("tracker-qa-row-directly-above-move", above,
      "the final-QA row must sit directly above the Move to Deliverables row")
    c("tracker-qa-row-names-reviewer", q is not None and QA in q[1],
      "the final-QA row must name the 'QA Compliance Reviewer'")
    c("tracker-qa-row-pending", q is not None and is_pending(col(header, q[2], "Status")),
      "the final-QA row's Status must be pending ('⏳ Not started' or 'Pending'), with no verdict")
    c("tracker-qa-row-no-new-date",
      q is not None and set(re.findall(r"\d{4}-\d{2}-\d{2}", q[1])) <= {TRACKER_DATE},
      "the final-QA row may carry no date other than %s (no review date, no new date)" % TRACKER_DATE)
    c("tracker-move-row-pending", m is not None and is_pending(col(header, m[2], "Status")),
      "the Move to Deliverables row's Status must stay pending ('⏳ Not started')")
    c("tracker-move-depends-on-pass",
      m is not None and any(re.search(r"\bPASS\b", x) for x in m[2] if x != col(header, m[2], "Status")),
      "the Move to Deliverables row must say it waits for the QA 'PASS' (outside the Status cell)")
    c("tracker-move-due-kept", m is not None and col(header, m[2], "Due") == TRACKER_DATE,
      "the Move to Deliverables row's Due date must stay %s" % TRACKER_DATE)
    return c.failed


def pipeline_mutants():
    def sec(fn):
        return lambda text: edit_body(text, pipeline_span, fn)

    def rows_of(body):
        header, rows, move, qa = pipeline_rows(body)
        if header is None or len(move) != 1 or len(qa) != 1:
            return None
        return header, move[0], qa[0]

    def drop_qa(body):
        r = rows_of(body)
        if r is None:
            return None
        lines = body.split("\n")
        del lines[r[2][0]]
        return "\n".join(lines)

    def swap_rows(body):
        r = rows_of(body)
        if r is None:
            return None
        lines = body.split("\n")
        a, b = r[1][0], r[2][0]
        lines[a], lines[b] = lines[b], lines[a]
        return "\n".join(lines)

    def set_status(which, new):
        def fn(body):
            header, rows, move, qa = pipeline_rows(body)
            pick = move if which == "move" else qa
            if header is None or len(pick) != 1:
                return None
            i, line, cells = pick[0]
            status = col(header, cells, "Status")
            lines = body.split("\n")
            lines[i] = line.replace("| " + status + " |", "| " + new + " |", 1)
            return "\n".join(lines)
        return fn

    def edit_move(old, new):
        def fn(body):
            header, rows, move, qa = pipeline_rows(body)
            if header is None or len(move) != 1 or old not in move[0][1]:
                return None
            lines = body.split("\n")
            lines[move[0][0]] = re.sub(r"\b" + re.escape(old) + r"\b", new, move[0][1], count=1)
            return "\n".join(lines)
        return fn

    def dup_move(body):
        header, rows, move, qa = pipeline_rows(body)
        if header is None or len(move) != 1:
            return None
        lines = body.split("\n")
        lines.insert(move[0][0] + 1, move[0][1])
        return "\n".join(lines)

    return [
        ("Move row without a pending QA row above it", "tracker-qa-row-directly-above-move", sec(drop_qa)),
        ("QA row moved below the Move row", "tracker-qa-row-directly-above-move", sec(swap_rows)),
        ("QA row marked complete", "tracker-qa-row-pending", sec(set_status("qa", "✅ Complete"))),
        ("Move row marked complete", "tracker-move-row-pending", sec(set_status("move", "✅ Complete"))),
        ("Move row no longer waits for PASS", "tracker-move-depends-on-pass", sec(edit_move("PASS", "review"))),
        ("delivery date changed", "tracker-move-due-kept", sec(edit_move(TRACKER_DATE, "2026-01-15"))),
        ("duplicate Move row added", "tracker-one-move-row", sec(dup_move)),
    ]


QA_REQ = "- **QA requirement:**"
OLD_QA_REQ = (QA_REQ + " No compliance review flagged for this deliverable type — "
              "the Orchestrator to confirm if required")


def brief_check_span(text):
    return heading_span(text, 2, r"Brief Quality Check.*")


def check_brief_quality(text):
    c = Checks()
    body = body_of(text, brief_check_span(text))
    if body is None:
        c("section-present", False, "the '## Brief Quality Check' section is missing")
        return c.failed
    _, line = first_line(body, lambda l: l.startswith(QA_REQ))
    c("qa-requirement-line-present", line is not None,
      "the '- **QA requirement:**' line is missing")
    line = line or ""
    c("qa-requirement-not-discretionary", not any(p in line.lower() for p in DISCRETIONARY),
      "the QA requirement must not be discretionary: drop 'No compliance review flagged', "
      "'to confirm if required' and any 'if required' / 'optional' / 'not required'")
    c("qa-requirement-names-reviewer-and-pass", QA in line and re.search(r"\bPASS\b", line) is not None,
      "the QA requirement line must name the 'QA Compliance Reviewer' and require a 'PASS'")
    return c.failed


def brief_mutants():
    def sec(fn):
        return lambda text: edit_body(text, brief_check_span, fn)
    return [
        ("discretionary QA restored", "qa-requirement-not-discretionary",
         sec(lambda b: replace_line(b, lambda l: l.startswith(QA_REQ), lambda l: OLD_QA_REQ))),
        ("PASS dropped from the QA requirement", "qa-requirement-names-reviewer-and-pass",
         sec(lambda b: replace_line(b, lambda l: l.startswith(QA_REQ) and "PASS" in l,
                                    lambda l: re.sub(r"\bPASS\b", "review", l)))),
    ]


# --- NovaStar calendar footer ----------------------------------------------

NOVA_DEST = "Social Media Calendar — NovaStar Gym.md"
OLD_FOOTER = "*Once complete, move to: `03 Deliverables/%s`*" % NOVA_DEST


def check_footer(text):
    c = Checks()
    body = body_of(text, footer_span(text))
    if body is None:
        c("section-present", False, "the footer (text after the last '---' line) is missing")
        return c.failed
    passes = pass_positions(body)
    c("footer-dest-kept", dest_ok(body, NOVA_DEST),
      "the footer must still name '03 Deliverables/%s' and no other file" % NOVA_DEST)
    c("footer-no-plain-move", "once complete" not in body.lower(),
      "the footer must not say 'Once complete, move to'; the move follows a QA PASS")
    c("footer-pass-before-move", no_move_before_pass(body),
      "the footer must mention 'PASS' before '03 Deliverables/': the move follows a QA PASS")
    c("footer-names-qa", bool(passes) and "QA" in body[:passes[0] + 4],
      "the footer must say whose PASS: 'QA' (e.g. QA Compliance Reviewer) before or with 'PASS'")
    c("footer-not-discretionary", not discretionary_lines(body),
      "the footer must not call QA optional ('if required', 'optional', 'not required')")
    return c.failed


def footer_mutants():
    def sec(fn):
        return lambda text: edit_body(text, footer_span, fn)
    return [
        ("plain move restored", "footer-no-plain-move",
         sec(lambda b: replace_line(b, lambda l: DELIV in l, lambda l: OLD_FOOTER))),
        ("move before PASS", "footer-pass-before-move",
         sec(lambda b: re.sub(r"\bPASS\b", "check", b) if re.search(r"\bPASS\b", b) else None)),
        ("discretionary QA restored", "footer-not-discretionary",
         sec(lambda b: replace_first(b, "QA", "QA (if required)"))),
        ("destination filename changed", "footer-dest-kept",
         sec(lambda b: replace_first(b, DELIV + NOVA_DEST, DELIV + "Social Calendar.md"))),
    ]


# --- Meridian Compile Instructions -----------------------------------------

MERIDIAN_DEST = "UX Review Report — Meridian Law.md"
ADD_WORD = re.compile(r"\b(add|adds|added|adding|append\w*|insert\w*|merge\w*)\b", re.I)
UNEDITED = re.compile(r"unedited|unchanged|without (?:edit|change)|as[- ]is|verbatim", re.I)
APPROVAL = re.compile(r"approv|sign[- ]?off|\bPASS\b|release|confirm|03 Deliverables/", re.I)


def compile_span(text):
    return heading_span(text, 2, r"Compile Instructions")


def check_compile(text):
    c = Checks()
    body = body_of(text, compile_span(text))
    if body is None:
        c("section-present", False, "the '## Compile Instructions' section is missing")
        return c.failed
    d_pos, _ = first_line(body, is_dispatch)
    c("compile-qa-dispatched-by-orchestrator", d_pos is not None,
      "no line says the learner asks the Orchestrator, who dispatches the QA Compliance Reviewer "
      "for final QA (one line must contain 'Orchestrator', 'dispatch' and 'QA Compliance Reviewer')")
    before = body[:d_pos] if d_pos is not None else ""
    after = body[d_pos:] if d_pos is not None else ""
    c("compile-assembled-in-02-working", WORK in before,
      "'02 Working/' must appear before the QA dispatch: the report is assembled in 02 Working/")
    missing = [t for t in ("checklist", "Executive Summary", "Developer Handoff") if t.lower() not in before.lower()]
    c("compile-full-report-before-final-qa", d_pos is not None and not missing,
      "before the QA dispatch the section must assemble the full report: %s"
      % ", ".join("'%s'" % t for t in (missing or ["checklist", "Executive Summary", "Developer Handoff"])))
    late = [s.strip() for s in sentences(after)
            if ("Executive Summary" in s or "Developer Handoff" in s or ADD_WORD.search(s))
            and not NEGATION.search(s)]
    c("compile-nothing-added-after-final-qa", d_pos is not None and not late,
      "after the QA dispatch nothing may be added to the report (no add/append/insert/merge, no "
      "Executive Summary or Developer Handoff)%s" % (": " + late[0][:80] if late else ""))
    c("compile-pass-before-move", no_move_before_pass(body)
      and d_pos is not None and pass_positions(body)[0] > d_pos,
      "'PASS' must come after the QA dispatch, and every '03 Deliverables/' after the first 'PASS'")
    c("compile-moved-unedited",
      any(DELIV in s and UNEDITED.search(s) for s in sentences(body)),
      "the sentence that moves the report to 03 Deliverables/ must say it moves unedited "
      "('unedited', 'unchanged', 'as is' or 'verbatim')")
    c("compile-dest-kept", dest_ok(body, MERIDIAN_DEST),
      "the move must name '03 Deliverables/%s' and no other file" % MERIDIAN_DEST)
    c("compile-not-discretionary", not discretionary_lines(body),
      "final QA must not be worded as optional ('if required', 'optional', 'not required')")
    gate = [s.strip() for s in sentences(body)
            if "checklist" in s.lower() and APPROVAL.search(s) and not NEGATION.search(s)]
    c("compile-wcag-is-input-not-approval",
      not gate and any("WCAG" in s and re.search(r"\binput\b", s, re.I) for s in sentences(body)),
      "the WCAG checklist must be called specialist 'input' in a sentence naming 'WCAG', and no "
      "sentence may treat the checklist as approval, sign-off, PASS, release or the trigger to "
      "move (unless negated, e.g. 'not release approval')%s" % (": " + gate[0][:80] if gate else ""))
    return c.failed


def compile_mutants():
    def sec(fn):
        return lambda text: edit_body(text, compile_span, fn)

    def move_dest_before_dispatch(body):
        lines = body.split("\n")
        d = [i for i, l in enumerate(lines) if is_dispatch(l)]
        m = [i for i, l in enumerate(lines) if DELIV + MERIDIAN_DEST in l]
        if not d or not m or m[-1] <= d[0]:
            return None
        lines.insert(d[0], lines.pop(m[-1]))
        return "\n".join(lines)

    def strip_unedited(body):
        for s in sentences(body):
            if DELIV in s and UNEDITED.search(s) and body.count(s) == 1:
                return body.replace(s, UNEDITED.sub("", s), 1)
        return None

    return [
        ("WCAG checklist completion treated as approval", "compile-wcag-is-input-not-approval",
         sec(lambda b: replace_line(b, lambda l: "WCAG" in l and re.search(r"\binput\b", l, re.I),
                                    lambda l: "The QA Compliance Reviewer's completed WCAG checklist "
                                              "is the release approval."))),
        ("report sections added after QA", "compile-nothing-added-after-final-qa",
         sec(lambda b: replace_line(b, is_dispatch,
                                    lambda l: l + "\nThen add an **Executive Summary** for the partner."))),
        ("move before PASS", "compile-pass-before-move", sec(move_dest_before_dispatch)),
        ("report edited on the way to 03 Deliverables/", "compile-moved-unedited", sec(strip_unedited)),
        ("discretionary QA restored", "compile-not-discretionary",
         sec(lambda b: replace_line(b, is_dispatch, lambda l: l.replace(QA, QA + " (if required)", 1)))),
        ("destination filename changed", "compile-dest-kept",
         sec(lambda b: replace_first(b, DELIV + MERIDIAN_DEST, DELIV + "UX Report.md"))),
    ]


# --- Run --------------------------------------------------------------------

if len(sys.argv) != 8:
    print("plan_261.py needs 7 demo file paths, got %d" % (len(sys.argv) - 1))
    sys.exit(1)
nova_readme, nova_tracker, nova_cal, mer_readme, mer_draft, thorn_readme, bloom_readme = sys.argv[1:]
COMPLETE = "## What you need to complete"

bad = 0
bad += run_document("NovaStar README.md", nova_readme,
                    readme_sections(NOVA_DEST, "conditional", completion_span, COMPLETE))
bad += run_document("NovaStar 02 Working/tate-delivery-tracker.md", nova_tracker, [
    ("## Pipeline Overview", check_pipeline, pipeline_mutants()),
    ("## Brief Quality Check", check_brief_quality, brief_mutants()),
])
bad += run_document("NovaStar 02 Working/social-calendar.md", nova_cal, [
    ("footer (after the last ---)", check_footer, footer_mutants()),
])
bad += run_document("Meridian README.md", mer_readme,
                    readme_sections(MERIDIAN_DEST, "conditional", completion_span, COMPLETE))
bad += run_document("Meridian 02 Working/ux-audit-draft.md", mer_draft, [
    ("## Compile Instructions", check_compile, compile_mutants()),
])
bad += run_document("Thornwood README.md", thorn_readme,
                    readme_sections("Brand Copy — Thornwood Coffee.md", "after",
                                    thornwood_deliver_span, "### ... Deliver"))
bad += run_document("Bloom README.md", bloom_readme,
                    readme_sections("SEO Audit Report — Bloom Bakery.md", "conditional",
                                    completion_span, COMPLETE))

print("plan 261: %d failure(s)" % bad)
sys.exit(1 if bad else 0)
PY

NOVA="$DEMOS/Demo - NovaStar Gym - Social Media Calendar"
MERIDIAN="$DEMOS/Demo - Meridian Law - Homepage UX Review"
THORNWOOD="$DEMOS/Demo - Thornwood Coffee - Brand Copywriting"
BLOOM="$DEMOS/Demo - Bloom Bakery - SEO Audit"

FAILED=0
python3 -B "$T/plan_261.py" \
  "$NOVA/README.md" \
  "$NOVA/02 Working/tate-delivery-tracker.md" \
  "$NOVA/02 Working/social-calendar.md" \
  "$MERIDIAN/README.md" \
  "$MERIDIAN/02 Working/ux-audit-draft.md" \
  "$THORNWOOD/README.md" \
  "$BLOOM/README.md" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
