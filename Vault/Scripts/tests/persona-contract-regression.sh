#!/usr/bin/env bash
# Regression test for who-decides-what contracts written in Markdown.
# Reads the real documents, checks the named sections, then checks that
# deliberately broken in-memory copies fail on the assertion that guards them.
#
# Legal determinations: whether a claim is legally defensible is reserved for
# qualified counsel. The legal-copy skill never states a
# lawful/unlawful conclusion and escalates to qualified counsel.
#
# Plan 277: validate.sh Check 5 refuses WebFetch, ctx_* and browser_* tools
# in a persona's frontmatter tools: even when the registry has an Active row
# for them. Only the Check 5 block is extracted and run, against synthetic
# personas; the whole validator is not run.
#
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

PERSONA=".claude/skills/legal-copy/SKILL.md"  # the legal-copy skill (plan 305 group 3; was the Legal and Compliance Writer persona)
QA_PERSONA=".claude/agents/qa-compliance-reviewer.md"

for f in "$PERSONA" "$QA_PERSONA"; do
  [ -f "$f" ] || { echo "Cannot find $f. Run this from the repo root."; exit 2; }
done
command -v python3 >/dev/null 2>&1 || { echo "python3 not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/persona-contract-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

cat > "$T/legal_writer.py" <<'PY'
import sys

persona_path = sys.argv[1]
qa_path = sys.argv[2]


def read(path):
    with open(path, encoding="utf-8") as fh:
        return fh.read()


def failures(persona, qa):
    """Names of the assertions this document fails."""
    out = []

    def check(name, ok):
        if not ok:
            out.append(name)

    # The persona refuses the determination and escalates.
    check("persona-no-lawful-unlawful-conclusion",
          'never states a "lawful/unlawful" conclusion' in persona)
    check("persona-escalates-to-qualified-counsel", "escalate to qualified counsel" in persona)
    # The verbatim disclaimer survives the move into the legal-copy skill.
    check("legal-notice-disclaimer-present",
          "> **LEGAL NOTICE:** This document was prepared" in persona
          and "It does not constitute legal advice." in persona)
    # A claim review never runs in the helper that wrote the copy.
    check("review-runs-in-fresh-helper",
          "always a fresh plain helper that did not write the copy" in persona)
    # A QA pass is not legal clearance either.
    check("qa-leaves-legal-interpretation-to-counsel",
          "Legal interpretation sits with counsel, not QA" in qa)
    return out


persona = read(persona_path)
qa = read(qa_path)
bad = 0

real = failures(persona, qa)
if real:
    bad += 1
    for name in real:
        print("FAIL: real documents: " + name)
else:
    print("PASS: real documents meet the legal-determination contract")


def swap(text, old, new):
    """Replace exactly one occurrence; None when the anchor is not there once."""
    return text.replace(old, new, 1) if text.count(old) == 1 else None


# (label, assertion that must fire, mutated persona, mutated QA persona)
mutations = [
    ("persona escalation to counsel removed", "persona-escalates-to-qualified-counsel",
     swap(persona, "escalate to qualified counsel", "resolve in-house"), qa),
    ("persona allowed a lawful/unlawful conclusion", "persona-no-lawful-unlawful-conclusion",
     swap(persona, 'never states a "lawful/unlawful" conclusion', 'may state a "lawful/unlawful" conclusion'), qa),
    ("disclaimer softened", "legal-notice-disclaimer-present",
     swap(persona, "It does not constitute legal advice.", "It is general guidance."), qa),
    ("review allowed in the writing helper", "review-runs-in-fresh-helper",
     swap(persona, "always a fresh plain helper that did not write the copy", "the helper that wrote the copy"), qa),
    ("QA allowed to interpret the law", "qa-leaves-legal-interpretation-to-counsel",
     persona, swap(qa, "Legal interpretation sits with counsel, not QA", "QA settles legal interpretation")),
]

for label, expected, m_persona, m_qa in mutations:
    if m_persona is None or m_qa is None:
        bad += 1
        print("FAIL: broken copy not built (anchor text missing): " + label)
        continue
    got = failures(m_persona, m_qa)
    if expected in got:
        print("PASS: broken copy rejected by " + expected + ": " + label)
    else:
        bad += 1
        print("FAIL: broken copy not rejected by " + expected + ": " + label)

sys.exit(1 if bad else 0)
PY

FAILED=0
python3 "$T/legal_writer.py" "$PERSONA" "$QA_PERSONA" || FAILED=1

# --- plan 277: Check 5 refuses web tools in frontmatter, whatever the registry says ---
# Runs the real Check 5 block of validate.sh, extracted at run time, against
# synthetic personas under $T, one persona per case. Each prohibited tool gets
# an Active registry row that matches it, so only the categorical refusal can
# fail it, and the FAIL line must say "never grantable" and name the tool.
# A control run of the same persona with no registry row proves the tool
# reaches Check 5's per-tool loop. Not covered (plan 277, Checkpoint A):
# whole-server grants (mcp__server, mcp__server__*), a flow list split over
# lines, a block item with a tab after the hyphen, and WebSearch.

VALIDATOR="Vault/Scripts/validate.sh"
[ -f "$VALIDATOR" ] || { echo "Cannot find $VALIDATOR. Run this from the repo root."; exit 2; }
P277="$T/plan277"
mkdir -p "$P277" || exit 2
awk -v out="$P277/check5.sh" '
  /^echo "--- Check 5:/ { s = NR; f = 1 }
  /^echo "--- Check 6:/ { e = NR; f = 0 }
  f { print > out }
  END { exit !(s && e > s) }
' "$VALIDATOR" || { echo "Check 5 or Check 6 marker missing in $VALIDATOR"; exit 2; }
[ -s "$P277/check5.sh" ] || { echo "Check 5 extract from $VALIDATOR is empty"; exit 2; }

cat > "$P277/run_check5.sh" <<'SH'
# Stubs for validate.sh's reporting helpers, then the extracted Check 5.
fail() { echo "FAIL: $*"; }
warn() { echo "WARN: $*"; }
pass() { echo "PASS: $*"; }
AGENTS_DIR="$1"
EXCEPTIONS_FILE="$2"
source "$3"
echo "check5_pass=$check5_pass"
SH

P277_N=0
# p277_run STEM TOOLS_LINES EOL ACTIVE_TOOL REMOVED_TOOL
# Writes one persona (TOOLS_LINES verbatim in its frontmatter; EOL lf or crlf)
# and a registry with at most one Active and one Removed row for it, both
# written as Check 5 matches them (stem and tool in backticks, columns 2 and 3).
# Leaves Check 5's output in P277_OUT and check5_pass in P277_PASS.
p277_run() {
  local stem=$1 tools=$2 eol=$3 active=$4 removed=$5 dir
  P277_N=$((P277_N + 1))
  dir="$P277/case$P277_N"
  mkdir -p "$dir/agents"
  printf -- '---\nname: %s\ndescription: plan 277 fixture\n%s\n---\n\nFixture body.\n' "$stem" "$tools" > "$dir/persona.txt"
  if [ "$eol" = crlf ]; then
    awk '{ printf "%s\r\n", $0 }' "$dir/persona.txt" > "$dir/agents/$stem.md"
  else
    cp "$dir/persona.txt" "$dir/agents/$stem.md"
  fi
  {
    printf '# Tool exceptions (fixture)\n\n## Active exceptions\n\n'
    printf '| Persona | Tool | Scope | Rationale | Approved | Approver |\n|---|---|---|---|---|---|\n'
    [ -n "$active" ] && printf '| `%s` | `%s` | fixture | fixture | 16/12/2026 | fixture |\n' "$stem" "$active"
    printf '\n## Removed / historical exceptions\n\n'
    printf '| Persona | Tool | Scope (when active) | Reason removed | Removed | Plan |\n|---|---|---|---|---|---|\n'
    [ -n "$removed" ] && printf '| `%s` | `%s` | fixture | fixture | 16/12/2026 | 277 |\n' "$stem" "$removed"
  } > "$dir/tool-exceptions.md"
  P277_OUT=$(bash "$P277/run_check5.sh" "$dir/agents" "$dir/tool-exceptions.md" "$P277/check5.sh" 2>&1)
  P277_PASS=$(printf '%s\n' "$P277_OUT" | sed -n 's/^check5_pass=//p')
}

p277_ok() { echo "PASS: plan 277: $1"; }
p277_bad() {
  FAILED=1
  echo "FAIL: plan 277: $1"
  printf '%s\n' "$P277_OUT" | grep -E '^(FAIL: |check5_pass=)' | sed 's/^/    /'
}

# True when one of Check 5's FAIL lines contains every argument.
p277_fail_line() {
  local lines needle
  lines=$(printf '%s\n' "$P277_OUT" | grep -F 'FAIL: ')
  for needle in "$@"; do
    lines=$(printf '%s\n' "$lines" | grep -F -- "$needle")
  done
  [ -n "$lines" ]
}

# p277_refused LABEL STEM TOOLS_LINES EOL TOOL [NAME_IN_MESSAGE]
p277_refused() {
  local label=$1 stem=$2 tools=$3 eol=$4 tool=$5 shown=${6:-$5}
  p277_run "$stem" "$tools" "$eol" "" ""
  if [ "$P277_PASS" = false ] && p277_fail_line "$stem.md" "$shown"; then
    p277_ok "$label reaches the per-tool loop"
  else
    p277_bad "$label is lost before the per-tool loop (no FAIL naming $shown without a registry row)"
  fi
  p277_run "$stem" "$tools" "$eol" "$tool" ""
  if [ "$P277_PASS" = false ] && p277_fail_line "$stem.md" "never grantable" "$shown"; then
    p277_ok "$label refused as never grantable despite a matching Active row"
  else
    p277_bad "$label not refused as never grantable despite a matching Active row"
  fi
}

# p277_allowed LABEL STEM TOOLS_LINES ACTIVE_TOOL
p277_allowed() {
  p277_run "$2" "$3" lf "$4" ""
  if [ "$P277_PASS" = true ] && ! p277_fail_line "FAIL: "; then
    p277_ok "$1 passes Check 5"
  else
    p277_bad "$1 does not pass Check 5"
  fi
}

# p277_rejected LABEL STEM TOOLS_LINES ACTIVE_TOOL REMOVED_TOOL NEEDLE...
p277_rejected() {
  local label=$1 stem=$2
  p277_run "$stem" "$3" lf "$4" "$5"
  shift 5
  if [ "$P277_PASS" = false ] && p277_fail_line "$stem.md" "$@"; then
    p277_ok "$label fails Check 5"
  else
    p277_bad "$label does not fail Check 5 with the expected message"
  fi
}

# Prohibited: one tool per persona, each with a matching Active row.
p277_refused "WebFetch (inline list)" p277-webfetch-inline \
  "tools: Read, WebFetch" lf WebFetch
p277_refused "WebFetch (block list)" p277-webfetch-block \
  $'tools:\n  - Read\n  - WebFetch' lf WebFetch
p277_refused "scoped WebFetch(domain:example.com) (inline list)" p277-webfetch-scoped \
  "tools: Read, WebFetch(domain:example.com)" lf "WebFetch(domain:example.com)"
p277_refused "quoted \"WebFetch\" (inline list)" p277-webfetch-quoted \
  'tools: Read, "WebFetch"' lf '"WebFetch"' WebFetch
p277_refused "single-quoted 'WebFetch' (block list)" p277-webfetch-single-quoted \
  $'tools:\n  - Read\n  - \'WebFetch\'' lf "'WebFetch'" WebFetch
p277_refused "ctx_search (bracketed list)" p277-ctx-search \
  "tools: [Read, Grep, ctx_search]" lf ctx_search
p277_refused "ctx_fetch_and_index (block list)" p277-ctx-fetch \
  $'tools:\n  - Read\n  - ctx_fetch_and_index' lf ctx_fetch_and_index
p277_refused "browser_navigate (block list, CRLF)" p277-browser-navigate \
  $'tools:\n  - Read\n  - browser_navigate' crlf browser_navigate
p277_refused "MCP-qualified ctx_execute (inline list, CRLF)" p277-mcp-ctx \
  "tools: Read, mcp__plugin_context-mode_context-mode__ctx_execute" crlf \
  mcp__plugin_context-mode_context-mode__ctx_execute
p277_refused "MCP-qualified browser_click (bracketed list)" p277-mcp-browser \
  "tools: [Read, mcp__playwright__browser_click]" lf mcp__playwright__browser_click
p277_refused "MCP-qualified WebFetch (block list)" p277-mcp-webfetch \
  $'tools:\n  - Read\n  - mcp__fetch__WebFetch' lf mcp__fetch__WebFetch

# Depth-1 rule unchanged: Agent and Task fail with the existing message.
p277_rejected "Agent with a matching Active row" p277-agent \
  "tools: Read, Agent" Agent "" "depth-1 invariant" "'Agent'"
p277_rejected "Task with a matching Active row" p277-task \
  "tools: Read, Task" Task "" "depth-1 invariant" "'Task'"

# Must pass: the baseline, a registered MCP extra, and registered lookalikes.
p277_allowed "six-tool baseline alone" p277-baseline \
  "tools: Read, Write, Edit, Glob, Grep, Bash" ""
p277_allowed "registered MCP extra mcp__figma__get_file" p277-figma \
  "tools: Read, mcp__figma__get_file" mcp__figma__get_file
p277_allowed "registered lookalike WebFetcher" p277-webfetcher \
  "tools: Read, WebFetcher" WebFetcher
p277_allowed "registered lookalike my_ctx_tool" p277-my-ctx-tool \
  "tools: Read, my_ctx_tool" my_ctx_tool
p277_allowed "registered lookalike mcp__server__prebrowser_x" p277-prebrowser \
  "tools: Read, mcp__server__prebrowser_x" mcp__server__prebrowser_x
p277_allowed "registered lookalike mcp__ctx_server__list (prefix in the server part)" p277-ctx-server \
  "tools: Read, mcp__ctx_server__list" mcp__ctx_server__list
p277_allowed "registered lookalike contextual" p277-contextual \
  "tools: Read, contextual" contextual

# Must fail: a grant recorded only under Removed / historical is not Active.
p277_rejected "mcp__figma__get_file with only a Removed row" p277-removed-only \
  "tools: Read, mcp__figma__get_file" "" mcp__figma__get_file \
  "has no Active row" "mcp__figma__get_file"

if [ "$FAILED" -ne 0 ]; then
  echo "RESULT: FAIL"
  exit 1
fi
echo "RESULT: PASS"
exit 0
