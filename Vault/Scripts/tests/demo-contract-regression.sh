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
# Plan 262: the Meridian and Bloom demos keep untested criteria apart from
# evidenced findings: a fourth status, "Not tested — evidence required", an
# untested total, no live-site or validator tasks, supplied Bloom scores kept,
# a fictional-input label on both drafts.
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

cat > "$T/plan_262.py" <<'PY'
"""Plan 262: untested criteria are kept apart from evidenced findings.
Arguments, in order: Meridian README, Meridian quinn-wcag-checklist,
Meridian ux-audit-draft, Bloom README, Bloom seo-audit-draft.
Plan 283 owns checklist row 1.4.3 and Meridian draft section 3: nothing here
reads them."""
import hashlib
import re
import sys

from demo_contract_lib import (
    Checks, NEGATION, body_of, edit_body, heading_span, replace_first,
    replace_line, replace_once, run_document, sentences,
)

LIT = "Not tested \u2014 evidence required"   # the one fixed status literal (em dash)
LIT_VARIANT = re.compile(r"not\s+tested\s*[-\u2010-\u2015:,]+\s*evidence\s+required", re.I)
UNTESTED = re.compile(r"\buntested\b|\bnot (?:yet )?tested\b", re.I)
NEG = re.compile(NEGATION.pattern + r"|\bcannot\b|\bcan't\b|\buntil\b|\binstead of\b|\brather than\b", re.I)
UNDET = re.compile(r"undetermined|not (?:yet )?determined|cannot be determined|can't be determined"
                   r"|\bpending\b|\bunknown\b", re.I)
EVIDENCE_REF = re.compile(r"\bevidence\b|\bsupplied\b|\bprovided\b|\bbrief\b|\bscreenshots?\b|\bfictional\b", re.I)
MISSING_EV = re.compile(r"\bmissing\b|\black(?:s|ing)?\b|\babsent\b|\b(?:what|which) evidence\b|\bneeded\b", re.I)
NA_FOR_MISSING = re.compile(
    r"(?:missing|untested|not (?:yet )?tested|no evidence|without evidence|unavailable)[^.;\n]{0,40}N/A"
    r"|N/A[^.;\n]{0,25}\b(?:for|when|where|if)\b[^.;\n]{0,25}"
    r"(?:missing|untested|not (?:yet )?tested|no evidence|without evidence|unavailable)", re.I)
CONFORMANCE_TOPIC = re.compile(r"\boverall\b|\bconform\w*|\bcomplian\w*", re.I)
CLAIM = re.compile(r"(?i:\bconform(?:s|ant)?\b|\bcompliant\b|\bmeets\b|\bachieved?\b|\bclaimed?\b|\bpasses\b)"
                   r"|\bPASS\b|\bPass(?:ed)?\b")
KFD = re.compile(r"\bkeyboard\b|\bfocus\b|\bDOM\b|\btab(?:bing)? (?:order|through)\b|\bscreen reader\b"
                 r"|\baccessibility tree\b", re.I)
KFD_CLAIM = re.compile(r"(?i:\bconform\w*|\bcompliant\b|\bmeets\b|\bsatisf\w*)|\bPASS\b|\bPass(?:es|ed)?\b")
COND = re.compile(r"\b(?:if|where|when|whenever|unless|once|depend\w*|conditional\w*|subject to)\b", re.I)
INSPECT_START = re.compile(r"(?:check|look (?:at|for)|walk through|inspect|visit|open|run|test|trace|browse"
                           r"|load|resize|tab through|measure|crawl|click|navigate|submit)\b", re.I)
LIVE_ANY = re.compile(r"\bwalk(?:s|ing)? through\b|\bas a user\b|\blive (?:site|page|form|homepage|website)\b"
                      r"|\breal (?:site|website|page|homepage)\b|\brun (?:it |them |this |the page )?against\b", re.I)
TOOLS = re.compile(r"validator|\bW3C\b|\bWAVE\b|\baxe\b|Lighthouse|PageSpeed|Rich Results Test"
                   r"|Search Console|Screaming Frog", re.I)
SCORE = re.compile(r"\bscores?\b", re.I)
FILL = re.compile(r"\b(?:fill(?: in)?|complete|calculate|assign|give|add|work out|enter|set)\b", re.I)
SCORE_OK = re.compile(r"unscored|not scored|\bonly\b|\bwhere\b|\bif\b|\bwhen\b|\bevidence\b|\bleave\b|\bmay\b"
                      r"|\bcan\b|\bunless\b", re.I)
UNSCORED = re.compile(r"\bunscored\b|\bnot scored\b|\bno score\b|\bwithout a score\b|\bleft blank\b"
                      r"|\bstays? blank\b", re.I)
LIVE_CLAIM = re.compile(r"\blive (?:assessment|audit|site|website|page|test|form)\b|\breal (?:site|website)\b"
                        r"|\bcomplete (?:live )?assessment\b|\bfull (?:live )?audit\b", re.I)
FICTIONAL = re.compile(r"fictional", re.I)
EXERCISE_INPUT = re.compile(r"exercise|input|observation", re.I)
BLOOM_SUPPLIED_DIGEST = "89b8de509c3fcb0fa18a982248a633e986b3b5881d26b6992c9a8ebb1e59262c"
OWNED_BY_283 = "1.4.3"
NOTE_ROWS = ("3.3.1", "4.1.2", "4.1.3")


def strip_lit(s):
    return s.replace(LIT, " ")


def clip(s):
    return s.strip()[:90]


def lead(s):
    """A sentence without its leading Markdown / HTML-comment markup."""
    return re.sub(r"^[\s<!\-*()_>]+", "", s)


def preamble_span(text):
    """Everything before the first '## ' heading: the document-level header."""
    m = re.search(r"^## ", text, re.M)
    return (0, m.start()) if m else None


def instructions_span(text):
    """Checklist instructions and status guidance: everything above '## 1.'."""
    m = re.search(r"^## 1\.", text, re.M)
    return (0, m.start()) if m else None


def numbered_span(n):
    return lambda text: heading_span(text, 2, r"%d\..*" % n)


def variants(text):
    return [m.group(0) for m in LIT_VARIANT.finditer(text) if m.group(0) != LIT]


def literal_check(c, text):
    bad = variants(text)
    c("untested-literal-exact", not bad,
      "the untested status must be written exactly `%s` (em dash, same capitals) wherever it "
      "appears; found '%s'" % (LIT, bad[0] if bad else ""))


def has_label(pre):
    return pre is not None and any(FICTIONAL.search(s) and EXERCISE_INPUT.search(s) for s in sentences(pre))


def label_check(c, text):
    c("fictional-label-at-document-level", has_label(body_of(text, preamble_span(text))),
      "the document header (above the first '## ' heading) needs one label saying the supplied "
      "observations are fictional exercise inputs: one sentence containing 'fictional' and "
      "'exercise', 'input' or 'observation'")


def live_prompts(body):
    bad = []
    for s in sentences(body):
        t = lead(s)
        neg = NEG.search(strip_lit(t))
        if LIVE_ANY.search(t) and not neg:
            bad.append(t)
        elif INSPECT_START.match(t) and not neg and not EVIDENCE_REF.search(strip_lit(t)):
            bad.append(t)
    return bad


def kfd_claims(text):
    return [s for s in sentences(text) if KFD.search(s) and KFD_CLAIM.search(s)
            and not EVIDENCE_REF.search(strip_lit(s)) and not NEG.search(strip_lit(s))]


def score_demands(text):
    return [s for s in sentences(text) if SCORE.search(s) and FILL.search(s)
            and not SCORE_OK.search(s) and not NEG.search(s)]


def readme_live_claims(text):
    return [s for s in sentences(text) if LIVE_CLAIM.search(s) and not NEG.search(s)]


def drop_lines(body, pred):
    lines = body.split("\n")
    kept = [l for l in lines if not pred(l)]
    return None if len(kept) == len(lines) else "\n".join(kept)


def prepend(span_fn, line):
    return lambda text: edit_body(text, span_fn, lambda b: "\n" + line + "\n" + b)


def whole(fn):
    return lambda text: fn(text)


# --- Meridian checklist ----------------------------------------------------

ROW_ID = re.compile(r"\d+(?:\.\d+)+")


def cells(line):
    return [x.strip() for x in line.strip().strip("|").split("|")]


def criteria_rows(text):
    """{criterion id: (line index, header list, cell list)} for every table row."""
    out, header = {}, None
    for i, line in enumerate(text.split("\n")):
        if line.startswith("#"):
            header = None
            continue
        if not line.lstrip().startswith("|"):
            continue
        c = cells(line)
        if "Status" in c and "Notes" in c:
            header = c
            continue
        if header and ROW_ID.fullmatch(c[0]) and len(c) == len(header):
            out[c[0]] = (i, header, c)
    return out


def set_cell(rid, col, value):
    def fn(text):
        rows = criteria_rows(text)
        if rid not in rows:
            return None
        i, header, c = rows[rid]
        c = list(c)
        c[header.index(col)] = value
        lines = text.split("\n")
        lines[i] = "| " + " | ".join(c) + " |"
        return "\n".join(lines)
    return fn


def without_283_row(text):
    rows = criteria_rows(text)
    if OWNED_BY_283 not in rows:
        return text
    lines = text.split("\n")
    del lines[rows[OWNED_BY_283][0]]
    return "\n".join(lines)


def check_instructions(text):
    c = Checks()
    body = body_of(text, instructions_span(text))
    if body is None:
        c("section-present", False, "no '## 1.' heading, so the instructions above it cannot be found")
        return c.failed
    missing = [n for n, rx in (("Pass", r"\bPass\b"), ("Fail", r"\bFail\b"), ("N/A", r"N/A"))
               if not re.search(rx, body)]
    if LIT not in body:
        missing.append("`%s`" % LIT)
    c("four-status-choices", not missing,
      "the instructions must offer four statuses: Pass, Fail, N/A and `%s` (exact characters); "
      "missing: %s" % (LIT, ", ".join(missing)))
    ss = sentences(body)
    c("pass-fail-need-source",
      any(re.search(r"\bPass\b", s) and re.search(r"\bsource", s, re.I) for s in ss)
      and any(re.search(r"\bFail\b", s) and re.search(r"\bsource", s, re.I) for s in ss),
      "the instructions must say Pass and Fail each need a source note (a sentence with 'Pass' "
      "and 'source', and one with 'Fail' and 'source'; one sentence may do both)")
    c("na-needs-reason", any("N/A" in s and re.search(r"\breason", s, re.I) for s in ss),
      "the instructions must say N/A needs a reason (one sentence with 'N/A' and 'reason')")
    c("untested-names-missing-evidence",
      any((LIT in s or UNTESTED.search(s)) and MISSING_EV.search(strip_lit(s)) for s in ss),
      "the instructions must say an untested item records what evidence is missing (one "
      "sentence naming the untested status or 'untested' plus 'missing', 'lacking', "
      "'which evidence' or 'needed')")
    return c.failed


def check_summary(text):
    c = Checks()
    body = body_of(text, heading_span(text, 2, r"Summary.*"))
    if body is None:
        c("section-present", False, "the '## Summary' section is missing")
        return c.failed
    totals = [l for l in body.split("\n") if re.search(r"\bTotal\b", l)]
    want = (("Pass", lambda l: re.search(r"\bPass\b", l)), ("Fail", lambda l: re.search(r"\bFail\b", l)),
            ("N/A", lambda l: "N/A" in l),
            ("untested", lambda l: UNTESTED.search(l) and "N/A" not in l))
    missing = [n for n, f in want if not any(f(l) for l in totals)]
    c("summary-four-totals", not missing,
      "the Summary must count four totals, one line each containing 'Total': Pass, Fail, N/A "
      "and the untested status; missing: %s" % ", ".join(missing))
    overall = [l for l in body.split("\n") if re.search(r"\bOverall\b", l)]
    ok = bool(overall) and UNDET.search(overall[0]) is not None and not (
        CLAIM.search(strip_lit(overall[0])) and not NEG.search(strip_lit(overall[0])))
    c("summary-overall-undetermined", ok,
      "the Summary's 'Overall' line must stay undetermined ('undetermined', 'pending' or "
      "'unknown') and claim no conformance")
    return c.failed


def check_checklist_whole(text):
    c = Checks()
    view = without_283_row(text)
    ss = sentences(view)
    literal_check(c, text)
    c("na-rule-stated",
      any("N/A" in s and NEG.search(UNTESTED.sub(" ", strip_lit(s)))
          and (re.search(r"\bevidence\b", strip_lit(s), re.I) or UNTESTED.search(strip_lit(s))) for s in ss),
      "the checklist must say N/A is never used for missing evidence (one sentence with 'N/A', "
      "a negation such as 'never' or 'not', and 'evidence' or 'untested')")
    bad = [s for s in ss if NA_FOR_MISSING.search(strip_lit(s)) and not NEG.search(UNTESTED.sub(" ", strip_lit(s)))]
    c("no-na-for-missing-evidence", not bad,
      "N/A must not be the way to record missing evidence%s" % (": " + clip(bad[0]) if bad else ""))
    c("undetermined-while-untested",
      any(UNDET.search(strip_lit(s)) and UNTESTED.search(s) for s in ss),
      "the checklist must say overall conformance stays undetermined while any item is untested "
      "(one sentence with 'undetermined', 'pending' or 'unknown' and the untested status or 'untested')")
    bad = [s for s in ss if UNTESTED.search(s) and CONFORMANCE_TOPIC.search(s) and CLAIM.search(strip_lit(s))
           and not NEG.search(strip_lit(s)) and not UNDET.search(strip_lit(s))]
    c("no-conformance-while-untested", not bad,
      "no sentence may claim overall conformance while items are untested%s"
      % (": " + clip(bad[0]) if bad else ""))
    bad = kfd_claims(view)
    c("keyboard-focus-dom-need-evidence", not bad,
      "a keyboard, focus or DOM check may not imply Pass or conformance without naming the "
      "evidence%s" % (": " + clip(bad[0]) if bad else ""))
    rows = criteria_rows(text)
    filled = [r for r, (_, h, cl) in rows.items() if r != OWNED_BY_283 and cl[h.index("Status")] != "\u2014"]
    c("rows-status-unfilled", bool(rows) and not filled,
      "shipped criteria rows keep their '\u2014' Status (row %s is not excluded); pre-filled: %s"
      % (OWNED_BY_283, ", ".join(filled) or "no criteria table found"))
    bad = []
    for r in NOTE_ROWS:
        if r not in rows:
            bad.append(r + " (row missing)")
            continue
        _, h, cl = rows[r]
        note = cl[h.index("Notes")]
        if not note or INSPECT_START.match(lead(note)) or not re.search(r"\bevidence\b", note, re.I):
            bad.append(r)
    c("row-notes-are-evidence-requests", not bad,
      "the Notes on rows %s must be requests for evidence: non-empty, containing 'evidence', and "
      "not opening with an inspection verb such as 'Check'; failing: %s"
      % (", ".join(NOTE_ROWS), ", ".join(bad)))
    return c.failed


def checklist_sections():
    instr = lambda fn: (lambda text: edit_body(text, instructions_span, fn))
    summ_span = lambda text: heading_span(text, 2, r"Summary.*")
    summ = lambda fn: (lambda text: edit_body(text, summ_span, fn))
    return [
        ("instructions and status guidance (above '## 1.')", check_instructions, [
            ("untested status dropped from the choices", "four-status-choices",
             instr(lambda b: b.replace(LIT, "") if LIT in b else None)),
            ("N/A reason rule dropped", "na-needs-reason",
             instr(lambda b: drop_lines(b, lambda l: "N/A" in l and re.search(r"\breason", l, re.I)))),
        ]),
        ("## Summary", check_summary, [
            ("untested total dropped", "summary-four-totals",
             summ(lambda b: drop_lines(b, lambda l: re.search(r"\bTotal\b", l) and UNTESTED.search(l)))),
            ("conformance claimed on the Overall line", "summary-overall-undetermined",
             summ(lambda b: replace_line(b, lambda l: re.search(r"\bOverall\b", l),
                                         lambda l: "**Overall WCAG 2.1 AA Status:** PASS \u2014 conforms to WCAG 2.1 AA"))),
        ]),
        ("whole checklist (row 1.4.3 left to plan 283)", check_checklist_whole, [
            ("N/A used as the missing-evidence state", "no-na-for-missing-evidence",
             instr(lambda b: b + "> If evidence is missing, set Status to **N/A**.\n\n")),
            ("N/A rule removed", "na-rule-stated",
             whole(lambda t: drop_lines(t, lambda l: "N/A" in l and NEG.search(UNTESTED.sub(" ", strip_lit(l)))
                                        and re.search(r"evidence|untested|not tested", strip_lit(l), re.I)))),
            ("conformance claimed while items are untested", "no-conformance-while-untested",
             summ(lambda b: "\nOverall conformance may be claimed as Pass while items are untested.\n" + b)),
            ("undetermined-while-untested rule removed", "undetermined-while-untested",
             whole(lambda t: drop_lines(t, lambda l: UNDET.search(strip_lit(l)) and UNTESTED.search(l)))),
            ("keyboard check implies conformance", "keyboard-focus-dom-need-evidence",
             instr(lambda b: b + "> A quick keyboard and focus check is enough to mark 2.1.1 and 2.4.7 Pass.\n\n")),
            ("row pre-filled as Pass", "rows-status-unfilled", set_cell("2.4.2", "Status", "Pass")),
            ("'Check...' note restored on row 3.3.1", "row-notes-are-evidence-requests",
             set_cell("3.3.1", "Notes", "Check enquiry form validation messages")),
            ("untested literal typed with a hyphen", "untested-literal-exact",
             whole(lambda t: replace_first(t, LIT, "Not tested - evidence required"))),
        ]),
    ]


# --- Drafts (Meridian sections 4-7, Bloom sections 3-5) ----------------------

def section_checker(span_fn, label, bloom):
    def check(text):
        c = Checks()
        body = body_of(text, span_fn(text))
        if body is None:
            c("section-present", False, "the section '%s' is missing" % label)
            return c.failed
        c("asks-for-evidence", re.search(r"\bevidence\b", body, re.I) is not None,
          "the section's prompts or comments must ask for evidence (the word 'evidence' must appear)")
        recs = body_of(body, heading_span(body, 3, r"Recommendations"))
        c("recommendations-conditional", recs is not None and COND.search(recs) is not None,
          "the '### Recommendations' prompt must make advice conditional on the evidence ('if', "
          "'where', 'when', 'unless', 'once', 'depending', 'conditional' or 'subject to')")
        bad = live_prompts(body)
        c("no-live-inspection", not bad,
          "no prompt or comment may send the learner to a live site or form (no 'walk through', "
          "'as a user', 'live site/page/form', and no sentence opening with Check / Look at / Visit / "
          "Open / Run / Test / Trace / Inspect unless it is about the supplied evidence): %s"
          % (clip(bad[0]) if bad else ""))
        bad = [s for s in sentences(body) if TOOLS.search(s) and not NEG.search(s)]
        c("no-external-tool", not bad,
          "no prompt or comment may tell the learner to run an external tool or validator%s"
          % (": " + clip(bad[0]) if bad else ""))
        if bloom:
            bad = score_demands(body)
            c("no-mandatory-score", not bad,
              "no prompt may demand a score regardless of evidence%s" % (": " + clip(bad[0]) if bad else ""))
        else:
            bad = kfd_claims(body)
            c("keyboard-focus-dom-need-evidence", not bad,
              "a keyboard, focus or DOM check may not imply conformance without naming the "
              "evidence%s" % (": " + clip(bad[0]) if bad else ""))
        return c.failed
    return check


def section_mutants(span_fn, bloom):
    def recs_unconditional(body):
        return edit_body(body, lambda b: heading_span(b, 3, r"Recommendations"),
                         lambda r: "\n\n*(List 3\u20134 prioritised actions)*\n\n---\n\n")
    out = [
        ("evidence request removed", "asks-for-evidence",
         lambda t: edit_body(t, span_fn, lambda b: drop_lines(b, lambda l: re.search(r"\bevidence\b", l, re.I)))),
        ("recommendations made unconditional", "recommendations-conditional",
         lambda t: edit_body(t, span_fn, recs_unconditional)),
    ]
    return out


MERIDIAN_SECTIONS = ((4, "Trust Signals"), (5, "Mobile Experience"), (6, "Page Speed Perception"),
                     (7, "Conversion Flow"))
BLOOM_SECTIONS = ((3, "Content Quality"), (4, "Schema Markup"), (5, "GEO Readiness"))


def meridian_draft_doc(text):
    c = Checks()
    label_check(c, text)
    literal_check(c, text)
    return c.failed


def meridian_draft_sections():
    out = [("document header", meridian_draft_doc, [
        ("fictional-input label removed", "fictional-label-at-document-level",
         lambda t: edit_body(t, preamble_span, lambda b: drop_lines(b, lambda l: FICTIONAL.search(l)))),
    ])]
    extra = {
        4: [("live inspection comment restored", "no-live-inspection",
             prepend(numbered_span(4), "<!-- Look at the live homepage: are there client logos? -->"))],
        5: [("validator restored in an HTML comment", "no-external-tool",
             prepend(numbered_span(5), "<!-- Tool: run the page through the W3C validator -->")),
            ("keyboard check implies conformance", "keyboard-focus-dom-need-evidence",
             prepend(numbered_span(5), "Tabbing through the form with the keyboard shows it conforms to WCAG 2.1 AA."))],
        7: [("live form walkthrough restored", "no-live-inspection",
             prepend(numbered_span(7), "*(Walk through the enquiry form as a user. How many fields?)*"))],
    }
    for n, title in MERIDIAN_SECTIONS:
        label = "## %d. %s" % (n, title)
        out.append((label, section_checker(numbered_span(n), label, False),
                    section_mutants(numbered_span(n), False) + extra.get(n, [])))
    return out


def score_rows(text):
    body = body_of(text, heading_span(text, 2, r"Score Summary"))
    if body is None:
        return None
    rows = {}
    for line in body.split("\n"):
        if line.lstrip().startswith("|"):
            c = cells(line)
            if len(c) >= 2:
                rows[c[0].strip("* ")] = c[1].strip("* ")
    return rows


def bloom_draft_doc(text):
    c = Checks()
    label_check(c, text)
    literal_check(c, text)
    c("validator-line-deleted", "validator" not in text.lower(),
      "the 'validator.schema.org' comment line must be deleted (no 'validator' anywhere in the draft)")
    rows = score_rows(text)
    if rows is None:
        c("section-present", False, "the '## Score Summary' table is missing")
        return c.failed
    heads = (re.search(r"^## 1\. Technical SEO\b.*\b6/10", text, re.M)
             and re.search(r"^## 2\. On-Page SEO\b.*\b5/10", text, re.M))
    c("supplied-scores-kept", rows.get("Technical SEO") == "6" and rows.get("On-Page SEO") == "5" and bool(heads),
      "the supplied scores stay: Technical SEO 6 and On-Page SEO 5 in the Score Summary, and "
      "'6/10' / '5/10' in the '## 1.' and '## 2.' headings")
    c("overall-unscored", "Overall" in rows and not re.search(r"\d", rows["Overall"]),
      "the Score Summary's Overall row must stay unscored (no number)")
    c("missing-scores-allowed", UNSCORED.search(text) is not None,
      "the draft must allow missing scores: say a category may stay unscored ('unscored', "
      "'not scored', 'no score' or 'left blank')")
    a = re.search(r"^## 1\. ", text, re.M)
    b = re.search(r"^## 3\. ", text, re.M)
    digest = None if not (a and b) else hashlib.sha256(
        text[a.start():b.start()].replace("\r\n", "\n").encode("utf-8")).hexdigest()
    c("supplied-findings-unchanged", digest == BLOOM_SUPPLIED_DIGEST,
      "sections '## 1. Technical SEO' and '## 2. On-Page SEO' (supplied scores and findings) must "
      "stay exactly as shipped")
    sec1 = body_of(text, numbered_span(1)(text)) or ""
    c("pagespeed-source-kept", "(PageSpeed Insights)" in sec1,
      "'(PageSpeed Insights)' must stay in section 1's Page Speed findings")
    return c.failed


def bloom_draft_sections():
    out = [("document header, Score Summary, sections 1-2", bloom_draft_doc, [
        ("validator instruction restored in an HTML comment", "validator-line-deleted",
         prepend(numbered_span(4), "<!-- Tool: validator.schema.org \u2014 run against homepage and /order -->")),
        ("fictional-input label removed", "fictional-label-at-document-level",
         lambda t: edit_body(t, preamble_span, lambda b: drop_lines(b, lambda l: FICTIONAL.search(l)))),
        ("supplied score deleted", "supplied-scores-kept",
         lambda t: replace_once(t, "| Technical SEO | 6 |", "| Technical SEO | \u2014 |")),
        ("Overall given a score", "overall-unscored",
         lambda t: replace_line(t, lambda l: l.lstrip().startswith("| **Overall**"),
                                lambda l: re.sub("\u2014", "6", l, count=1))),
        ("supplied finding edited", "supplied-findings-unchanged",
         lambda t: replace_once(t, "51/100", "60/100")),
        ("PageSpeed Insights source removed", "pagespeed-source-kept",
         lambda t: replace_once(t, " (PageSpeed Insights)", "")),
        ("missing-score allowance removed", "missing-scores-allowed",
         lambda t: drop_lines(t, lambda l: UNSCORED.search(l))),
    ])]
    extra = {
        3: [("inspection comment restored", "no-live-inspection",
             prepend(numbered_span(3), "<!-- Check: last blog post date, word counts on key pages -->"))],
        4: [("validator restored in an HTML comment", "no-external-tool",
             prepend(numbered_span(4), "<!-- Tool: validator.schema.org \u2014 run against homepage and /order -->"))],
        5: [("mandatory score demanded", "no-mandatory-score",
             prepend(numbered_span(5), "<!-- Give this section a score out of 10. -->"))],
    }
    for n, title in BLOOM_SECTIONS:
        label = "## %d. %s" % (n, title)
        out.append((label, section_checker(numbered_span(n), label, True),
                    section_mutants(numbered_span(n), True) + extra.get(n, [])))
    return out


# --- READMEs -----------------------------------------------------------------

def readme_checker(meridian):
    def check(text):
        c = Checks()
        literal_check(c, text)
        c("readme-allows-untested", UNTESTED.search(text) is not None,
          "the README must allow explicitly untested entries (name the untested status or say "
          "'untested' / 'not tested')")
        if meridian:
            bad = [l for l in text.split("\n") if "N/A" in l and LIT not in l]
            c("readme-status-list-includes-untested", LIT in text and not bad,
              "every README line that lists statuses (mentions 'N/A') must also list `%s`%s"
              % (LIT, ": " + clip(bad[0]) if bad else ""))
        else:
            c("readme-allows-unscored", UNSCORED.search(text) is not None,
              "the README must allow unscored categories ('unscored', 'not scored', 'no score' or 'left blank')")
        bad = score_demands(text)
        c("readme-no-mandatory-score", not bad,
          "the README may not demand scores or an Overall score regardless of evidence%s"
          % (": " + clip(bad[0]) if bad else ""))
        bad = readme_live_claims(text)
        c("readme-no-live-assessment", not bad,
          "the README may not ask for or claim a complete live assessment%s" % (": " + clip(bad[0]) if bad else ""))
        return c.failed
    return check


def readme_sections(meridian):
    out = [
        ("live assessment claimed", "readme-no-live-assessment",
         lambda t: t + "\nRun a complete live assessment of the client's site.\n"),
        ("untested allowance removed", "readme-allows-untested",
         lambda t: drop_lines(t, lambda l: UNTESTED.search(l))),
    ]
    if meridian:
        out.append(("untested status dropped from the status list", "readme-status-list-includes-untested",
                    lambda t: replace_line(t, lambda l: "N/A" in l and LIT in l, lambda l: l.replace(LIT, ""))))
    else:
        out += [
            ("mandatory invented score", "readme-no-mandatory-score",
             lambda t: t + "\nFill in every remaining row of the score table, including the Overall score.\n"),
            ("unscored allowance removed", "readme-allows-unscored",
             lambda t: drop_lines(t, lambda l: UNSCORED.search(l))),
        ]
    return [("whole README (evidence wording; plan 261's delivery steps unread)", readme_checker(meridian), out)]


# --- Run ---------------------------------------------------------------------

if len(sys.argv) != 6:
    print("plan_262.py needs 5 demo file paths, got %d" % (len(sys.argv) - 1))
    sys.exit(1)
mer_readme, mer_checklist, mer_draft, bloom_readme, bloom_draft = sys.argv[1:]

bad = 0
bad += run_document("plan 262 Meridian README.md", mer_readme, readme_sections(True))
bad += run_document("plan 262 Meridian 02 Working/quinn-wcag-checklist.md", mer_checklist, checklist_sections())
bad += run_document("plan 262 Meridian 02 Working/ux-audit-draft.md", mer_draft, meridian_draft_sections())
bad += run_document("plan 262 Bloom README.md", bloom_readme, readme_sections(False))
bad += run_document("plan 262 Bloom 02 Working/seo-audit-draft.md", bloom_draft, bloom_draft_sections())

print("plan 262: %d failure(s)" % bad)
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
python3 -B "$T/plan_262.py" \
  "$MERIDIAN/README.md" \
  "$MERIDIAN/02 Working/quinn-wcag-checklist.md" \
  "$MERIDIAN/02 Working/ux-audit-draft.md" \
  "$BLOOM/README.md" \
  "$BLOOM/02 Working/seo-audit-draft.md" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
