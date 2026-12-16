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
# Plan 263: the Thornwood demo teaches one checkpoint sequence (audience,
# Checkpoint A request to the Orchestrator, options 4-6, one Checkpoint B
# request, then plan 261's final QA) and shows one labelled example request,
# never a runnable dispatch call. Dispatch wording is banned in all four files,
# HTML comments included. Example text is only ever read, never executed.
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

cat > "$T/plan_263.py" <<'PY'
"""Plan 263: the Thornwood demo teaches the advisor-checkpoint sequence and
shows a safe example request, never a runnable dispatch call.
Arguments, in order: Thornwood README, checkpoint-log, finn-copy-doc,
remi-brand-positioning. The README's Deliver step belongs to plan 261: here it
is only the end anchor of the sequence, its wording is not read. Every check
reads the file as text; nothing in an example is executed."""
import re
import sys

from demo_contract_lib import NEGATION, Checks, body_of, edit_body, heading_span, run_document, sentences

LABEL = "EXAMPLE ONLY — not an instruction"
FIELDS = ("the task context", "a pointer to the current plan or draft",
          "the specific question", "which checkpoint this is (A or B)")
ADVISER = r"(?:senior adviser\b|@\{senioradviser\}|odin\b)"
OPT46 = r"4\s*[–—-]\s*6"

# Whole-token bans, case-insensitive, read on the text with * and ` removed,
# HTML comments included.
BANS = (
    ("no-agent-call", re.compile(r"\b(?:agent|task)\s*\((?!s\))", re.I),
     "no 'Agent(' or 'Task(' call, not even as an example or inside a comment"),
    ("no-agent-tool", re.compile(r"\bagent\s+tool\b", re.I), "the words 'Agent tool' must not appear"),
    ("no-subagent-type", re.compile(r"\bsubagent[\s_-]*type\b", re.I), "'subagent_type' must not appear"),
    ("no-general-purpose", re.compile(r"\bgeneral[\s_-]+purpose\b", re.I), "'general-purpose' must not appear"),
    ("no-model-key", re.compile(r"\bmodel\b[\"'`]?\s*[:=]", re.I), "no 'model:' key (no model override)"),
    ("no-model-name", re.compile(r"\b(?:opus|sonnet|haiku|fable)\b", re.I),
     "no model name ('opus', 'sonnet', 'haiku', 'fable') as a whole word"),
    ("no-you-are", re.compile(r"\byou\s+are\b", re.I),
     "the words 'you are' must not appear anywhere (no prompt addressed to an agent)"),
    ("no-paste-placeholder", re.compile(r"\[\s*paste\b", re.I), "no '[paste ...' placeholder"),
    ("no-invocation", re.compile(r"\binvocations?\b", re.I), "the word 'invocation' must not appear"),
    ("no-invoke-adviser", re.compile(r"\binvok\w*\b[^.;\n]{0,40}?" + ADVISER, re.I),
     "never 'invoke the Senior Adviser' (the Orchestrator dispatches it)"),
    ("no-run-checkpoint-with",
     re.compile(r"\brun(?:s|ning)?\s+(?:\S+\s+){0,3}?checkpoint\s+[ab]\b[^.;\n]*?\bwith\b", re.I),
     "never 'run Checkpoint A/B ... with' (the persona requests a checkpoint from the Orchestrator)"),
)
CONSULT = re.compile(
    r"\b(?:ask(?:s|ed|ing)?|tell(?:s|ing)?|consult(?:s|ed|ing)?|address(?:es|ed|ing)?|message(?:s|d)?"
    r"|contact(?:s|ed|ing)?|quer(?:y|ies|ied)|call(?:s|ed|ing)?|dispatch(?:es|ed|ing)?"
    r"|check(?:s|ed|ing)?\s+with)\s+(?:with\s+)?(?:the\s+)?" + ADVISER, re.I)
SECOND_PERSON = re.compile(r"\b(?:you|your|yours|yourself|yourselves)\b", re.I)
IMPERATIVES = set("respond reply answer use act write return give ignore follow read run dispatch invoke call "
                  "paste review check tell explain provide consider pretend assume keep make be please apply "
                  "log record ensure focus limit".split())


def plain(text):
    return text.replace("*", "").replace("`", "")


def where(text, m):
    if m is None:
        return ""
    n = text.count("\n", 0, m.start()) + 1
    ls = text.rfind("\n", 0, m.start()) + 1
    le = text.find("\n", m.end())
    le = len(text) if le == -1 else le
    return " (line %d: '...%s...')" % (n, text[max(ls, m.start() - 30):min(le, m.end() + 30)].strip())


def clip(s):
    return s.strip()[:90]


def fences(text):
    """Fenced blocks: info string, line index of the opening and closing
    fence (closing = number of lines when unclosed), lines inside."""
    lines, out, i = text.split("\n"), [], 0
    while i < len(lines):
        m = re.match(r"^[ \t]*(`{3,}|~{3,})[ \t]*(\S*)", lines[i])
        if not m:
            i += 1
            continue
        mark, j = m.group(1), i + 1
        while j < len(lines) and not re.match(r"^[ \t]*" + re.escape(mark[0]) + "{%d,}[ \t]*$" % len(mark), lines[j]):
            j += 1
        out.append({"info": m.group(2), "open": i, "close": j, "inside": lines[i + 1:j]})
        i = j + 1
    return out


def labelled(f):
    return f["info"].lower() == "text" and bool(f["inside"]) and f["inside"][0].strip() == LABEL


def direct_consults(p):
    bad = []
    for s in sentences(p):
        for m in CONSULT.finditer(s):
            if not NEGATION.search(s) and not re.search(r"orchestrator", s[:m.start()], re.I):
                bad.append(s)
    return bad


# --- Whole file: forbidden dispatch wording (all four files) -----------------

def ban_check(is_readme):
    def check(text):
        c = Checks()
        p = plain(text)
        for name, rx, msg in BANS:
            m = rx.search(p)
            c(name, m is None, msg + where(p, m))
        bad = direct_consults(p)
        c("no-direct-adviser-consult", not bad,
          "only the Orchestrator dispatches the Senior Adviser; no ask / tell / consult / check with / "
          "call / dispatch of the Senior Adviser by anyone else%s" % (": " + clip(bad[0]) if bad else ""))
        bad = [f for f in fences(text) if not labelled(f)]
        c("no-unlabelled-example", not bad,
          "every fenced block must be a ```text fence whose first line inside is '%s'%s"
          % (LABEL, " (fence at line %d)" % (bad[0]["open"] + 1) if bad else ""))
        if is_readme:
            m = re.search(r"\binvok\w*", p, re.I)
            c("readme-no-invoke-wording", m is None,
              "the README must not use 'invoke' in any form (learning objectives and 'What's already "
              "done' included)%s" % where(p, m))
        return c.failed
    return check


def append(s):
    return lambda text: text + "\n" + s + "\n"


def ban_mutants(is_readme):
    out = [
        ("runnable Agent( call in a comment", "no-agent-call", append("<!-- AGENT(prompt) -->")),
        ("Task( call in a comment", "no-agent-call", append("<!-- Task(prompt) -->")),
        ("'Agent tool' in a comment", "no-agent-tool", append("<!-- Use the AGENT TOOL for this. -->")),
        ("subagent_type in a comment", "no-subagent-type", append("<!-- Subagent_Type: senior-adviser -->")),
        ("general-purpose agent in a comment", "no-general-purpose",
         append("<!-- the General-Purpose agent type -->")),
        ("model: override in a comment", "no-model-key", append('<!-- Model: "x" -->')),
        ("pasted 'You are' prompt in a comment", "no-you-are", append("<!-- YOU ARE the Senior Adviser now. -->")),
        ("'[paste' placeholder in a comment", "no-paste-placeholder", append("<!-- Brief: [Paste the brief] -->")),
        ("'invocation' in a comment", "no-invocation", append("<!-- see the log for the Invocation format -->")),
        ("'Invoke the Senior Adviser' in a comment", "no-invoke-adviser",
         append("<!-- Invoke the Senior Adviser here. -->")),
        ("'Run Checkpoint A with' in a comment", "no-run-checkpoint-with",
         append("<!-- Run Checkpoint A with the Senior Adviser before drafting. -->")),
        ("direct 'Check with @{SeniorAdviser}' note", "no-direct-adviser-consult",
         append("<!-- Check with @{SeniorAdviser} first. -->")),
        ("direct persona dispatch", "no-direct-adviser-consult",
         append("<!-- The Copywriter dispatches the Senior Adviser. -->")),
        ("unlabelled text fence", "no-unlabelled-example", append("```text\nthe task context: copy\n```")),
        ("labelled fence that is not a text fence", "no-unlabelled-example", append("```\n" + LABEL + "\n```")),
    ]
    out += [("model name '%s' in a comment" % n, "no-model-name", append("<!-- pin it to %s -->" % n))
            for n in ("Opus", "SONNET", "haiku", "Fable")]
    if is_readme:
        out.append(("'invoke' restored in the learning objectives", "readme-no-invoke-wording",
                    lambda t: edit_body(t, lambda x: heading_span(x, 2, r"Learning objectives"),
                                        lambda b: "\n- How to invoke a checkpoint" + b)))
    return out


def whole(is_readme):
    return ("whole file (dispatch wording, comments included)", ban_check(is_readme), ban_mutants(is_readme))


# --- README: the sequence in 'What you need to complete' ---------------------

def completion_span(text):
    return heading_span(text, 2, r"What you need to complete")


def is_a_req(l):
    return "Checkpoint A" in l and "Orchestrator" in l and re.search(r"request", l, re.I) is not None


def is_b_req(l):
    return "Checkpoint B" in l and "Orchestrator" in l and re.search(r"request", l, re.I) is not None


def is_draft(l):
    """The step that drafts options 4-6: not a heading, not either checkpoint
    request, no 'Checkpoint B', no 'before' (as in 'before drafting')."""
    return (re.search(OPT46, l) is not None and re.search(r"\b(?:draft|complete|write)\w*", l, re.I) is not None
            and not l.lstrip().startswith("#") and not is_a_req(l) and not is_b_req(l)
            and "Checkpoint B" not in l and re.search(r"\bbefore\b", l, re.I) is None)


def readme_lines(text):
    """Plain lines of the section, and the index of the Deliver heading
    (plan 261's step; the sequence must end before it)."""
    body = body_of(text, completion_span(text))
    if body is None:
        return None, None
    lines = plain(body).split("\n")
    d = [i for i, l in enumerate(lines) if re.match(r"^### .*\bDeliver\b", l)]
    return lines, (d[0] if d else None)


def first(lines, pred, end=None):
    for i, l in enumerate(lines[:end]):
        if pred(l):
            return i
    return None


def check_readme(text):
    c = Checks()
    lines, deliver = readme_lines(text)
    if lines is None:
        c("section-present", False, "the section '## What you need to complete' is missing")
        return c.failed
    end = deliver if deliver is not None else len(lines)
    aud = first(lines, lambda l: re.search(r"\baudience\b", l, re.I), end)
    a = first(lines, is_a_req, end)
    d = first(lines, is_draft, end)
    bs = [i for i, l in enumerate(lines[:end]) if is_b_req(l)]
    c("readme-audience-step", aud is not None, "no step mentions completing the 'audience' section")
    c("readme-checkpoint-a-request", a is not None,
      "no line says the Copywriter returns a Checkpoint A request to the Orchestrator (one line must "
      "contain 'Checkpoint A', 'request' and 'Orchestrator')")
    c("readme-drafting-step", d is not None,
      "no step drafts options 4–6 (a line with '4–6' and 'draft' / 'complete' / 'write' and no "
      "'Checkpoint')")
    c("readme-checkpoint-b-request-once", len(bs) == 1,
      "exactly one line before the Deliver step must hold the Checkpoint B request ('Checkpoint B', "
      "'request' and 'Orchestrator'); found %d" % len(bs))
    order = [aud, a, d, bs[0] if bs else None, deliver]
    c("readme-sequence-order", None not in order and order == sorted(order) and len(set(order)) == 5,
      "the order must be: audience step, Checkpoint A request, drafting options 4–6, Checkpoint B "
      "request, then the Deliver step (line positions in the section: %s)"
      % ", ".join("-" if x is None else str(x + 1) for x in order))
    early = [l for i, l in enumerate(lines[:end]) if "Checkpoint B" in l and (d is None or i < d)]
    c("readme-checkpoint-b-after-drafting", d is not None and not early,
      "'Checkpoint B' may not appear before the step that drafts options 4–6%s"
      % (": " + clip(early[0]) if early else ""))
    return c.failed


def readme_mutants():
    def sec(fn):
        def build(text):
            body = body_of(text, completion_span(text))
            if body is None:
                return None
            lines = body.split("\n")
            pl = [plain(l) for l in lines]
            new = fn(lines, pl)
            return None if new is None else edit_body(text, completion_span, lambda b: "\n".join(new))
        return build

    def move(src_pred, dst_pred):
        def fn(lines, pl):
            s, t = first(pl, src_pred), first(pl, dst_pred)
            if s is None or t is None or s < t:
                return None
            line = lines.pop(s)
            lines.insert(t, line)
            return lines
        return fn

    def insert_before(pred, new):
        def fn(lines, pl):
            i = first(pl, pred)
            return None if i is None else lines[:i] + [new] + lines[i:]
        return fn

    def dup(pred):
        def fn(lines, pl):
            i = first(pl, pred)
            return None if i is None else lines[:i + 1] + [lines[i]] + lines[i + 1:]
        return fn

    def drop_a(lines, pl):
        hit = [i for i, l in enumerate(pl) if is_a_req(l)]
        if not hit:
            return None
        return [("4. Get Checkpoint A advice." if i == hit[0] else l) for i, l in enumerate(lines) if i not in hit[1:]]

    aud = lambda l: re.search(r"\baudience\b", l, re.I)
    return [
        ("Checkpoint A request moved above the audience step", "readme-sequence-order", sec(move(is_a_req, aud))),
        ("drafting of options 4-6 moved above the Checkpoint A request", "readme-sequence-order",
         sec(move(is_draft, is_a_req))),
        ("Checkpoint B requested before options 4-6", "readme-checkpoint-b-after-drafting",
         sec(insert_before(is_draft, "6. Ask the Orchestrator to request Checkpoint B on headlines 1–3."))),
        ("Checkpoint B requested twice", "readme-checkpoint-b-request-once", sec(dup(is_b_req))),
        ("Checkpoint A request dropped", "readme-checkpoint-a-request", sec(drop_a)),
    ]


# --- checkpoint-log.md: the example request ----------------------------------

def field_hits(inside):
    hits = []
    for k, ph in enumerate(FIELDS):
        rx = re.compile(r"^\s*(?:[-*]\s*)?" + re.escape(ph) + r"\s*:(.*)$", re.I)
        hits.append([(n, m.group(1).strip()) for n, l in enumerate(inside) for m in [rx.match(l)] if m])
    return hits


def strip_field(line):
    for ph in FIELDS:
        m = re.match(r"^\s*(?:[-*]\s*)?" + re.escape(ph) + r"\s*:(.*)$", line, re.I)
        if m:
            return m.group(1)
    return line


def example(text):
    lab = [f for f in fences(text) if labelled(f)]
    return lab, (lab[0] if len(lab) == 1 else None)


def check_log_example(text):
    c = Checks()
    lab, f = example(text)
    c("log-example-present", f is not None,
      "the log needs exactly one example request: a ```text fence whose first line inside is "
      "'%s' (found %d)" % (LABEL, len(lab)))
    inside = f["inside"][1:] if f else []
    hits = field_hits(inside)
    problems = []
    for ph, h in zip(FIELDS, hits):
        if len(h) != 1:
            problems.append("'%s:' labelled %d times" % (ph, len(h)))
        elif not h[0][1]:
            problems.append("'%s:' has no value on its line" % ph)
    rows = [h[0][0] for h in hits if len(h) == 1]
    if not problems and rows != sorted(rows):
        problems.append("labels out of the SOP's order")
    c("log-example-four-fields", f is not None and not problems,
      "the example must carry the four request fields, once each, as labels with a value on the same "
      "line, in this order: %s; %s" % ("; ".join("'%s:'" % p for p in FIELDS),
                                       ", ".join(problems) or "no example found"))
    body = "\n".join(inside)
    m = SECOND_PERSON.search(body)
    c("log-example-third-person", m is None,
      "the example is descriptive third person: no 'you' / 'your'%s" % where(body, m))
    bad = []
    for l in inside:
        for s in sentences(strip_field(l)):
            w = re.match(r"^[\s\-*>\"'(]*([A-Za-z]+)", s)
            if w and w.group(1).lower() in IMPERATIVES:
                bad.append(s)
    c("log-example-no-imperatives", not bad,
      "no sentence or field value in the example may open with an instruction verb (%s)%s"
      % (", ".join(sorted(IMPERATIVES)), ": " + clip(bad[0]) if bad else ""))
    after = ""
    if f is not None:
        rest = text.split("\n")[f["close"] + 1:]
        stop = next((i for i, l in enumerate(rest) if re.match(r"^#{1,2} ", l)), len(rest))
        after = plain("\n".join(rest[:stop]))
    ok = any(re.search(r"\bonly\b", s, re.I) and "Orchestrator" in s and re.search(r"dispatch", s, re.I)
             and re.search(ADVISER, s, re.I) and re.search(r"\bverdict\b", s, re.I)
             and re.search(r"\bback\b", s, re.I) for s in sentences(after))
    c("log-orchestrator-only-dispatch", ok,
      "after the example, before the next heading, one sentence must say only the Orchestrator "
      "dispatches the Senior Adviser and routes the verdict back ('only', 'Orchestrator', 'dispatch', "
      "'Senior Adviser', 'verdict', 'back')")
    return c.failed


def log_example_mutants():
    def fence_edit(fn):
        def build(text):
            lab, f = example(text)
            if f is None:
                return None
            lines = text.split("\n")
            new = fn(lines[f["open"] + 1:f["close"]])
            return None if new is None else "\n".join(lines[:f["open"] + 1] + new + lines[f["close"]:])
        return build

    def drop_field(k):
        def fn(inside):
            h = field_hits(inside[1:])[k]
            return None if len(h) != 1 else inside[:h[0][0] + 1] + inside[h[0][0] + 2:]
        return fn

    def swap(inside):
        h = field_hits(inside[1:])
        if len(h[0]) != 1 or len(h[2]) != 1:
            return None
        a, b = h[0][0][0] + 1, h[2][0][0] + 1
        inside = list(inside)
        inside[a], inside[b] = inside[b], inside[a]
        return inside

    def empty(inside):
        h = field_hits(inside[1:])[2]
        if len(h) != 1:
            return None
        inside = list(inside)
        inside[h[0][0] + 1] = FIELDS[2] + ":"
        return inside

    def drop_only(text):
        lab, f = example(text)
        if f is None:
            return None
        lines = text.split("\n")
        rest = lines[f["close"] + 1:]
        kept = [l for l in rest if not (re.search(r"\bonly\b", l, re.I) and "Orchestrator" in l)]
        return None if len(kept) == len(rest) else "\n".join(lines[:f["close"] + 1] + kept)

    out = [
        ("example label removed (unlabelled example)", "log-example-present",
         fence_edit(lambda i: i[1:] if i else None)),
        ("field labels out of order", "log-example-four-fields", fence_edit(swap)),
        ("'the specific question' left empty", "log-example-four-fields", fence_edit(empty)),
        ("second person in the example", "log-example-third-person",
         fence_edit(lambda i: i[:1] + ["Your answer goes in the log."] + i[1:])),
        ("imperative in the example", "log-example-no-imperatives",
         fence_edit(lambda i: i[:1] + ["Respond in 100 words or fewer."] + i[1:])),
        ("Orchestrator-only sentence removed", "log-orchestrator-only-dispatch", drop_only),
    ]
    out += [("field missing: '%s'" % ph, "log-example-four-fields", fence_edit(drop_field(k)))
            for k, ph in enumerate(FIELDS)]
    return out


# --- checkpoint-log.md: entries ----------------------------------------------

def entries(text):
    out = []
    for m in re.finditer(r"^## (Entry\b.*)$", text, re.M):
        nxt = re.compile(r"^#{1,2} ", re.M).search(text, m.end())
        end = nxt.start() if nxt else len(text)
        title, body = m.group(1), plain(text[m.end():end])
        a, b = re.search(r"\bCheckpoint A\b", title), re.search(r"\bCheckpoint B\b", title)
        kind = "A" if a and not b else "B" if b and not a else "?"
        dm = re.search(r"^\s*Date:\s*(.*)$", body, re.M)
        pending = dm is None or not dm.group(1).strip() or re.search(
            r"fill in|pending|not yet|to be ", dm.group(1), re.I) is not None
        out.append({"title": title, "kind": kind, "pending": pending, "start": m.start(), "end": end,
                    "body": body})
    return out


def check_log_entries(text):
    c = Checks()
    es = entries(text)
    p = plain(text)
    c("log-entry-1-is-the-example",
      bool(es) and es[0]["kind"] == "A" and not es[0]["pending"] and es[0]["title"].startswith("Entry 1"),
      "the first '## Entry' heading must be 'Entry 1 ... Checkpoint A', with a filled-in Date (the earlier "
      "handoff kept to show the format)")
    bi = [i for i, e in enumerate(es) if e["kind"] == "B"]
    c("log-one-checkpoint-b-entry", len(bi) == 1,
      "exactly one '## Entry ...' heading must name Checkpoint B (found %d)" % len(bi))
    c("log-checkpoint-b-entry-pending", len(bi) == 1 and es[bi[0]]["pending"],
      "the Checkpoint B entry must stay pending: its 'Date:' says 'fill in' or 'pending'")
    c("log-pending-checkpoint-a-entry",
      len(bi) == 1 and bi[0] >= 2 and es[bi[0] - 1]["kind"] == "A" and es[bi[0] - 1]["pending"],
      "a pending learner Checkpoint A entry ('## Entry N - Checkpoint A ...', 'Date:' saying 'fill in' "
      "or 'pending') must sit after Entry 1 and directly before the Checkpoint B entry; entries found: %s"
      % ", ".join("%s%s" % (e["kind"], " (pending)" if e["pending"] else "") for e in es))
    miss = [e["title"][:30] for e in es if not re.search(r"^\s*Requested by:", e["body"], re.M)]
    c("log-entries-requested-by", bool(es) and not miss,
      "every entry needs a 'Requested by:' field; missing in: %s" % (", ".join(miss) or "no entries"))
    miss = [e["title"][:30] for e in es
            if not re.search(r"^\s*Dispatched by:[^\n]*\bOrchestrator\b", e["body"], re.M)]
    c("log-entries-dispatched-by-orchestrator", bool(es) and not miss,
      "every entry needs 'Dispatched by: the Orchestrator'; missing or wrong in: %s" % (", ".join(miss) or "no entries"))
    m = re.search(r"consulted by|what i asked", p, re.I)
    c("log-no-old-field-names", m is None,
      "the old field names 'Consulted by' and 'What I asked' must be gone%s" % where(p, m))
    cand = sentences(es[0]["body"]) if es else []
    for para in re.split(r"\n[ \t]*\n", p):
        if re.search(r"\bEntry 1\b", para):
            cand += sentences(para)
    ok = any(NEGATION.search(s) and re.search(r"approv", s, re.I) and re.search(OPT46, s) for s in cand)
    c("log-entry1-not-approval", ok,
      "the log must say Entry 1 does not approve options 4–6: a sentence with a negation, 'approv...' "
      "and '4–6', inside Entry 1 or in a paragraph that names 'Entry 1'")
    c("log-entry1-carries-forward", bool(es) and re.search(r"Headlines " + OPT46 + r" to include", es[0]["body"]) is not None,
      "Entry 1 must keep its 'Headlines 4–6 to include...' line as carried-forward input")
    return c.failed


def log_entry_mutants():
    def pend_a(text):
        es = entries(text)
        bi = [i for i, e in enumerate(es) if e["kind"] == "B"]
        if len(bi) != 1 or bi[0] < 1 or es[bi[0] - 1]["kind"] != "A" or not es[bi[0] - 1]["pending"] \
                or bi[0] - 1 == 0:
            return None, None
        return es[bi[0] - 1], es[bi[0]]

    def drop_pending(text):
        a, b = pend_a(text)
        return None if a is None else text[:a["start"]] + text[a["end"]:]

    def a_after_b(text):
        a, b = pend_a(text)
        if a is None:
            return None
        return text[:a["start"]] + text[a["end"]:b["end"]] + text[a["start"]:a["end"]] + text[b["end"]:]

    def drop_lines(pred):
        def fn(text):
            lines = text.split("\n")
            kept = [l for l in lines if not pred(l)]
            return None if len(kept) == len(lines) else "\n".join(kept)
        return fn

    def first_line_sub(pred, fn):
        def build(text):
            lines = text.split("\n")
            for i, l in enumerate(lines):
                if pred(l):
                    lines[i] = fn(l)
                    return "\n".join(lines)
            return None
        return build

    def dup_b(text):
        es = [e for e in entries(text) if e["kind"] == "B"]
        return None if len(es) != 1 else text[:es[0]["end"]] + text[es[0]["start"]:es[0]["end"]] + text[es[0]["end"]:]

    return [
        ("pending learner Checkpoint A entry removed", "log-pending-checkpoint-a-entry", drop_pending),
        ("pending learner Checkpoint A entry moved after Checkpoint B", "log-pending-checkpoint-a-entry", a_after_b),
        ("second Checkpoint B entry", "log-one-checkpoint-b-entry", dup_b),
        ("Entry 1 not-an-approval sentence removed", "log-entry1-not-approval",
         drop_lines(lambda l: re.search(r"approv", l, re.I) and re.search(OPT46, l) and NEGATION.search(l))),
        ("Entry 1 carried-forward line removed", "log-entry1-carries-forward",
         drop_lines(lambda l: re.search(r"Headlines " + OPT46 + r" to include", l))),
        ("'Consulted by' restored", "log-no-old-field-names",
         first_line_sub(lambda l: "Requested by" in l, lambda l: l.replace("Requested by", "Consulted by", 1))),
        ("'What I asked' restored", "log-no-old-field-names",
         first_line_sub(lambda l: "Requested by" in l, lambda l: l + "\n\n**What I asked:**")),
        ("'Requested by' dropped from an entry", "log-entries-requested-by",
         first_line_sub(lambda l: re.search(r"^\W*Requested by:", l), lambda l: "")),
        ("'Dispatched by' names the persona", "log-entries-dispatched-by-orchestrator",
         first_line_sub(lambda l: re.search(r"^\W*Dispatched by:", l), lambda l: "**Dispatched by:** the Copywriter")),
    ]


# --- finn-copy-doc.md ----------------------------------------------------------

def options(lines):
    """[(number, line index, headline value)] from plain lines."""
    idx = [(int(m.group(1)), i) for i, l in enumerate(lines) for m in [re.match(r"^\s*Option (\d+)\s*$", l)] if m]
    out = []
    for k, (n, i) in enumerate(idx):
        end = idx[k + 1][1] if k + 1 < len(idx) else len(lines)
        for l in lines[i:end]:
            if re.match(r"^#{1,6} ", l):
                break
            m = re.match(r"^[\s>]*Headline:\s*(.*)$", l)
            if m:
                out.append((n, i, m.group(1).strip()))
                break
        else:
            out.append((n, i, ""))
    return out


def drafted(v):
    return bool(re.search(r"[A-Za-z]", v)) and "draft here" not in v.lower() and not re.fullmatch(r"\(.*\)", v)


def check_finn(text):
    c = Checks()
    lines = plain(text).split("\n")
    opts = options(lines)
    nums = [n for n, _, _ in opts]
    state = ["%d:%s" % (n, "done" if drafted(v) else "open") for n, _, v in opts]
    ok = nums == [1, 2, 3, 4, 5, 6] and all(drafted(v) == (n <= 3) for n, _, v in opts)
    c("finn-options-three-done-three-open", ok,
      "the doc must keep Options 1–6: 1–3 with written headlines, 4–6 still unfinished "
      "('(draft here)' or empty); found %s" % (", ".join(state) or "no 'Option N' lines"))
    o6 = next((i for n, i, _ in opts if n == 6), None)
    early = [l for i, l in enumerate(lines) if re.search(r"checkpoint b\b", l, re.I) and (o6 is None or i < o6)]
    c("finn-checkpoint-b-after-option-6", o6 is not None and not early,
      "Checkpoint B comes once options 4–6 are drafted: 'Checkpoint B' may only appear below the "
      "'Option 6' block (comments included)%s" % (": " + clip(early[0]) if early else ""))
    heads = [l for l in lines if re.match(r"^#{1,6} .*\bCheckpoint B\b", l, re.I)]
    c("finn-checkpoint-b-section-once", len(heads) == 1,
      "exactly one heading may name Checkpoint B (found %d)" % len(heads))
    st = [l for l in lines if re.search(r"Checkpoint B status:", l, re.I)]
    c("finn-checkpoint-b-pending", len(st) == 1 and re.search(r"pending", st[0], re.I) is not None,
      "one 'Checkpoint B status:' line saying PENDING (found %d status lines)" % len(st))
    moves = [s for s in sentences("\n".join(lines)) if "03 Deliverables" in s]
    bad = [s for s in moves if "README" not in s or re.search(r"Checkpoint|\bPASS\b|\bQA\b", s, re.I)]
    c("finn-move-rule-points-to-readme", bool(moves) and not bad,
      "the move rule (any sentence naming '03 Deliverables') must point at the README's delivery step "
      "and not restate the gate: it names 'README' and has no 'Checkpoint', 'PASS' or 'QA'%s"
      % (": " + clip(bad[0]) if bad else "" if moves else ": no sentence names 03 Deliverables"))
    return c.failed


def finn_mutants():
    def line_edit(pred, fn):
        def build(text):
            lines = text.split("\n")
            for i, l in enumerate(lines):
                if pred(plain(l)):
                    new = fn(l)
                    if new is None:
                        return None
                    lines[i:i + 1] = new if isinstance(new, list) else [new]
                    return "\n".join(lines)
            return None
        return build

    def opt_headline(n, value):
        def build(text):
            lines = text.split("\n")
            pl = [plain(l) for l in lines]
            for num, i, _ in options(pl):
                if num == n:
                    for j in range(i, len(lines)):
                        if re.match(r"^[\s>]*Headline:", pl[j]):
                            lines[j] = "> **Headline:** " + value
                            return "\n".join(lines)
            return None
        return build

    is_opt4 = lambda l: re.match(r"^\s*Option 4\s*$", l)
    is_move = lambda l: "03 Deliverables" in l
    return [
        ("Checkpoint B moved before headlines 4-6", "finn-checkpoint-b-after-option-6",
         line_edit(is_opt4, lambda l: ["> **Before drafting headlines 4–6:** request Checkpoint B.", "", l])),
        ("second Checkpoint B section", "finn-checkpoint-b-section-once",
         lambda t: t + "\n## Checkpoint B — again\n"),
        ("Checkpoint B marked complete", "finn-checkpoint-b-pending",
         line_edit(lambda l: re.search(r"Checkpoint B status:", l, re.I),
                   lambda l: "**Checkpoint B status:** COMPLETE")),
        ("option 4 pre-drafted", "finn-options-three-done-three-open", opt_headline(4, "Beans worth the trip.")),
        ("option 3 headline emptied", "finn-options-three-done-three-open", opt_headline(3, "*(draft here)*")),
        ("move rule restates the QA gate", "finn-move-rule-points-to-readme",
         line_edit(is_move, lambda l: l.rstrip().rstrip(".") + ", after the QA PASS.")),
        ("move rule no longer points at the README", "finn-move-rule-points-to-readme",
         line_edit(is_move, lambda l: l.replace("README", "brief") if "README" in l else None)),
    ]


# --- remi-brand-positioning.md -------------------------------------------------

def handoff_span(text):
    return heading_span(text, 2, r"Handoff\b.*")


def a_request_sentence(s):
    return ("Checkpoint A" in s and "Orchestrator" in s and re.search(r"request", s, re.I)
            and re.search(r"\bbefore\b", s, re.I) and re.search(r"draft", s, re.I))


def check_remi(text):
    c = Checks()
    body = body_of(text, handoff_span(text))
    if body is None:
        c("section-present", False, "the '## Handoff ...' section is missing")
        return c.failed
    c("remi-handoff-checkpoint-a-request", any(a_request_sentence(s) for s in sentences(plain(body))),
      "the handoff must say the Copywriter returns a Checkpoint A request to the Orchestrator before "
      "drafting: one sentence with 'Checkpoint A', 'request', 'Orchestrator', 'before' and 'draft'")
    return c.failed


def remi_mutants():
    return [
        ("Checkpoint A request dropped from the handoff", "remi-handoff-checkpoint-a-request",
         lambda t: edit_body(t, handoff_span,
                             lambda b: b.replace("Checkpoint A", "the review") if "Checkpoint A" in b else None)),
    ]


# --- Run -------------------------------------------------------------------------

if len(sys.argv) != 5:
    print("plan_263.py needs 4 demo file paths, got %d" % (len(sys.argv) - 1))
    sys.exit(1)
readme, log, finn, remi = sys.argv[1:]

bad = 0
bad += run_document("plan 263 Thornwood README.md", readme, [
    ("## What you need to complete (sequence; Deliver step left to plan 261)", check_readme, readme_mutants()),
    whole(True),
])
bad += run_document("plan 263 Thornwood 02 Working/checkpoint-log.md", log, [
    ("example request", check_log_example, log_example_mutants()),
    ("entries ('## Entry ...' headings)", check_log_entries, log_entry_mutants()),
    whole(False),
])
bad += run_document("plan 263 Thornwood 02 Working/finn-copy-doc.md", finn, [
    ("options 1-6 and Checkpoint B", check_finn, finn_mutants()),
    whole(False),
])
bad += run_document("plan 263 Thornwood 02 Working/remi-brand-positioning.md", remi, [
    ("## Handoff to Finn", check_remi, remi_mutants()),
    whole(False),
])

print("plan 263: %d failure(s)" % bad)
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
python3 -B "$T/plan_263.py" \
  "$THORNWOOD/README.md" \
  "$THORNWOOD/02 Working/checkpoint-log.md" \
  "$THORNWOOD/02 Working/finn-copy-doc.md" \
  "$THORNWOOD/02 Working/remi-brand-positioning.md" || FAILED=1

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
