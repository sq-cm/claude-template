#!/usr/bin/env bash

# validate.sh — Template Vault Consistency Checker
#
# Runs 24 read-only checks to verify the vault's structural invariants.
# Call before committing template changes to surface drift early.
#
# Usage:
#   bash Vault/Scripts/validate.sh
#
# Exit code:
#   0  — all FAIL checks passed (warnings may still be present)
#   1  — one or more FAIL checks did not pass
#
# ──────────────────────────────────────────────────────────────────────────────
# EXIT-CODE CONTRACT (Odin correction 8)
#
# FAIL → exit 1:
#   Check 1  — theme-map path-table file missing from .claude/agents/
#   Check 2  — orphan agent file not in path table
#   Check 3  — token-without-row or row-without-token (after carve-outs)
#   Check 4  — unmapped @{Token} in governance files
#   Check 4  — hardcoded excluded path (Resources/Onboarding/Demos/) is missing
#   Check 5  — Agent/Task (any form) in persona frontmatter tools: / tool outside baseline without an Active exception row
#   Check 6  — broken internal markdown link
#   Check 7  — live agent/skill count does not match README assertion
#   Check 8  — required seed file missing
#   Check 9  — settings.json hook/statusLine script path does not exist
#   Check 9  — command file missing frontmatter or description:
#   Check 10 — persona model: pin or effort: value missing or outside documented set/enum
#   Check 11 — skill SKILL.md missing, malformed frontmatter, or description over the 1024-char loader cap
#   Check 14 — REQUIRED_KEYS plugin flag maps to a disabled plugin (F21(f) coupling), or no tier2_plugin_* key extracted
#   Check 16 — output-style missing name/description frontmatter, or duplicate style name
#   Check 18 — shell script fails bash -n syntax parse
#   Check 21 — tracked folder-tier CLAUDE.md (bar .claude/agents/) not an @AGENTS.md stub, or no sibling AGENTS.md;
#              root CLAUDE.md not exactly @Vault/Rules/all-agents.md, or that file untracked;
#              tracked AGENTS.md with no tracked sibling CLAUDE.md stub
#   Check 24 — AGENTS.md over 9,000 characters; load-orchestrator-rules.sh missing, untracked,
#              or not registered under SessionStart in settings.json
#   Check 25 — soft-limit hook (soft-limit-precompact/inject/clear.sh) missing, untracked, or not
#              registered under its events and matchers; env CLAUDE_CODE_AUTO_COMPACT_WINDOW unset
#
# WARN → non-fatal, exit unaffected:
#   Check 4  — unmapped @{Token} in Projects/ or Vault/Memory/Notes/ (minus known-benign allowlist)
#   Check 9  — prose `/command` reference with no command file, skill, or built-in
#   Check 10 — model-pin or effort-tier count differs from its tripwire constant
#   Check 11 — skill description shorter than the 40-char routing floor
#   Check 11 — skill body shorter than the 200-char stub floor
#   Check 12 — merged PR (recent history) missing a CHANGELOG.md entry, not exempt
#   Check 13 — settings.json marketplace and SETUP.md accepted-risk table disagree
#   Check 15 — context.md injected size over the 3,072-byte budget
#   Check 17 — Learn-page catalog entry unmatched on disk, or vice versa (minus LEARN_OMITTED)
#   Check 17 — Learn page LAST_SYNCED stamp does not match the file's last commit date, or its anchor is missing
#   Check 17 — Learn page summary count does not match the live SLASH_COMMANDS entry count, or its anchor is missing
#   Check 19 — Learn cheat-sheet Markdown/HTML twin: a structural leg (slots, examples, lead-ins, checklist, template lines, sections) differs or extracts nothing
#   Check 20 — locale-severity sites out of lockstep: owner heading/table shape changed, a summary lost the compliance-sensitive block carve-out, or a § pointer no longer names the owner
#   Check 22 — .githooks/pre-commit or pre-push not executable (skipped on Windows or when core.hooksPath ≠ .githooks)
#   Check 23 — settings.json marketplace key differs from the name Claude Code registered that repo under (skipped when no local registry)
# ──────────────────────────────────────────────────────────────────────────────

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

MAP_FILE="$PROJECT_ROOT/Vault/Memory/theme-name-map.md"
AGENTS_DIR="$PROJECT_ROOT/.claude/agents"
EXCEPTIONS_FILE="$PROJECT_ROOT/Vault/Memory/tool-exceptions.md"

# Colour output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

fail_count=0
warn_count=0

fail() {
    echo -e "${RED}  FAIL: $1${NC}"
    ((fail_count++))
}

warn() {
    echo -e "${YELLOW}  WARN: $1${NC}"
    ((warn_count++))
}

pass() {
    echo -e "${GREEN}  PASS: $1${NC}"
}

echo ""
echo "=== Template Vault Validator ==="
echo "    Project root: $PROJECT_ROOT"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Prerequisite: map file must exist (Check 8 handles seed files, but we need it
# for checks 1-4 — abort early with a clear message if missing).
# ──────────────────────────────────────────────────────────────────────────────
if [ ! -f "$MAP_FILE" ]; then
    echo -e "${RED}FATAL: theme-name-map.md not found at $MAP_FILE — cannot run checks 1-4.${NC}"
    echo -e "${RED}       Run Check 8 result will also FAIL for this missing seed file.${NC}"
    fail_count=1
    echo ""
    echo "Summary: FAIL ($fail_count fail, $warn_count warn) — fatal prerequisite missing"
    exit 1
fi

# ──────────────────────────────────────────────────────────────────────────────
# Shared theme-map parser (also sourced by sync-theme.sh): load_yaml_lines,
# get_yaml_tokens, get_path_table_files, get_path_table_tokens,
# get_file_for_token. Schema changes edit lib/map-parse.sh once.
# ──────────────────────────────────────────────────────────────────────────────
source "$SCRIPT_DIR/lib/map-parse.sh"

# All YAML token lines
yaml_lines=$(load_yaml_lines "$MAP_FILE")

# ──────────────────────────────────────────────────────────────────────────────
# Check 1 — every `filename.md` in the path table exists in .claude/agents/
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 1: Path-table files exist in .claude/agents/ ---"
check1_pass=true
while IFS= read -r fname; do
    if [ -f "$AGENTS_DIR/$fname" ]; then
        : # exists — silent
    else
        fail "Path-table entry '$fname' not found at $AGENTS_DIR/$fname"
        check1_pass=false
    fi
done < <(get_path_table_files)

$check1_pass && pass "All path-table files exist in .claude/agents/"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 2 — every .claude/agents/*.md appears in the path table (no orphans)
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 2: No orphan agent files ---"
check2_pass=true
path_table_files=$(get_path_table_files)
for fpath in "$AGENTS_DIR"/*.md; do
    fname=$(basename "$fpath")
    [[ "$fname" == "CLAUDE.md" || "$fname" == "AGENTS.md" ]] && continue  # folder-tier CLAUDE.md/AGENTS.md is not a persona (Folder-Tier CLAUDE.md SOP)
    if echo "$path_table_files" | grep -qxF "$fname"; then
        : # found — silent
    else
        fail "Agent file '$fname' is not listed in the path table (orphan)"
        check2_pass=false
    fi
done

$check2_pass && pass "All agent files appear in the path table"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 3 — YAML tokens ↔ path-table rows match 1:1
#           (excluding Studio and Orchestrator, matching sync-theme.sh lines 84,87-90)
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 3: YAML tokens and path-table rows match 1:1 ---"
check3_pass=true
yaml_tokens=$(get_yaml_tokens)
path_table_tokens=$(get_path_table_tokens)

# Token in YAML but not in path table
while IFS= read -r tok; do
    if ! echo "$path_table_tokens" | grep -qxF "$tok"; then
        fail "YAML token '$tok' has no corresponding path-table row"
        check3_pass=false
    fi
done < <(echo "$yaml_tokens")

# Token in path table but not in YAML
while IFS= read -r tok; do
    if ! echo "$yaml_tokens" | grep -qxF "$tok"; then
        fail "Path-table token '$tok' has no corresponding YAML entry"
        check3_pass=false
    fi
done < <(echo "$path_table_tokens")

$check3_pass && pass "YAML tokens and path-table rows match 1:1"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 4 — @{Token} references resolve to known YAML tokens
#
# Odin correction 4: before excluding hardcoded paths, assert they EXIST.
# A missing excluded path is a FAIL (silent skip = silent broken check).
#
# Two passes:
#   (a) Governance files (.claude/, Resources/ excl. Demos, AGENTS.md root and
#       folder-tier, Vault/Rules/all-agents.md, README.md) → FAIL
#   (b) Projects/ and Vault/Memory/Notes/ → WARN
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 4: @{Token} references resolve to known YAML tokens ---"
check4_pass=true

# All known tokens (YAML block, including Studio and Orchestrator, drop RoleToken placeholder)
all_known_tokens=$(echo "$yaml_lines" | while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    line="${line%%#*}"
    token=$(trim "${line%%:*}")
    echo "$token"
done)

# Odin correction 4: assert excluded path exists before silently skipping it
DEMOS_DIR="$PROJECT_ROOT/Resources/Onboarding/Demos"
if [ ! -d "$DEMOS_DIR" ]; then
    fail "Hardcoded excluded path does not exist: $DEMOS_DIR — exclusion rule is broken (typo or directory moved)"
    check4_pass=false
fi

# Governance sources: .claude/, Resources/ (excluding Demos/), AGENTS.md (root and
# folder-tier — Resources/SOPs/AGENTS.md is covered by the Resources/ grep),
# Vault/Rules/all-agents.md (shared rules, plan 228), README.md.
# Root CLAUDE.md imports Vault/Rules/all-agents.md; folder-tier CLAUDE.md files are
# one-line @AGENTS.md stubs (Check 21).
# Use -E regex only, never -P (Odin correction 7 applies here too: no GNU -P in Git Bash)
governance_tokens=$(
    {
        grep -rEho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/.claude/" 2>/dev/null
        grep -rEho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/Resources/" \
            --exclude-dir="$(basename "$DEMOS_DIR")" 2>/dev/null
        grep -Eho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/AGENTS.md" \
            "$PROJECT_ROOT/Vault/Rules/all-agents.md" \
            "$PROJECT_ROOT/Vault/Memory/AGENTS.md" \
            "$PROJECT_ROOT/Projects/Template/03 Deliverables/AGENTS.md" 2>/dev/null
        grep -Eho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/README.md" 2>/dev/null
    } | sed 's/@{//;s/}//' | sort -u
)

while IFS= read -r tok; do
    [[ -z "$tok" ]] && continue
    [[ "$tok" == "RoleToken" ]] && continue  # literal placeholder — drop
    if ! echo "$all_known_tokens" | grep -qxF "$tok"; then
        fail "Unmapped @{$tok} in governance files"
        check4_pass=false
    fi
done < <(echo "$governance_tokens")

$check4_pass && pass "All @{Token} references in governance files are mapped"

# WARN pass: Projects/ and Vault/Memory/Notes/
warn_sources=()
[ -d "$PROJECT_ROOT/Projects" ] && warn_sources+=("$PROJECT_ROOT/Projects")
[ -d "$PROJECT_ROOT/Vault/Memory/Notes" ] && warn_sources+=("$PROJECT_ROOT/Vault/Memory/Notes")

# Known-benign tokens: standing false positives in Projects/ and Vault/Memory/Notes/.
# Exact whole-line match only (grep -qxF) — never substring: single-letter 'n' would
# collide under a substring test.
#   CopyWriter — historical quote of a fixed casing defect in 2026-06 audit records.
#                NOTE residual risk: one case-flip from the live 'Copywriter' token, so a
#                future @{CopyWriter} typo in Projects/Notes will not warn.
#   n          — git stash syntax `stash@{n}` quoted in a memory note, not a token.
#   PaidMediaSpecialist — the Velora hiring demo's made-up role
#                (`02 Working/roster-announcement-template.md`), seen once the demo
#                is copied into Projects/ to run. NOTE residual risk: a real, unmapped
#                @{PaidMediaSpecialist} in Projects/Notes will not warn.
#   Token      — deliberate "any token" placeholder in specs and notes.
#   UXDesigner — historical quote of a fixed stale token in 2026-06 audit records.
KNOWN_BENIGN_TOKENS=$'CopyWriter\nn\nPaidMediaSpecialist\nToken\nUXDesigner'

if [ ${#warn_sources[@]} -gt 0 ]; then
    warn_tokens=$(
        for src in "${warn_sources[@]}"; do
            grep -rEho '@\{[A-Za-z]+\}' "$src" 2>/dev/null
        done | sed 's/@{//;s/}//' | sort -u
    )
    while IFS= read -r tok; do
        [[ -z "$tok" ]] && continue
        [[ "$tok" == "RoleToken" ]] && continue
        echo "$KNOWN_BENIGN_TOKENS" | grep -qxF "$tok" && continue  # known-benign — drop
        if ! echo "$all_known_tokens" | grep -qxF "$tok"; then
            warn "Unmapped @{$tok} in Projects/Vault/Memory/Notes (non-fatal)"
        fi
    done < <(echo "$warn_tokens")
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 5 — persona frontmatter tools: list validation
#
# Odin correction 5: extract tools ONLY from YAML frontmatter (first ---…--- block).
# Baseline = Read, Write, Edit, Glob, Grep, Bash
# FAIL if Agent or Task appears in any form (bare or with arguments, e.g.
# Agent(general-purpose)) — the registry cannot exempt it.
# FAIL if an extra tool has no row in tool-exceptions.md's Active table naming
# both the persona's file stem and the tool in backticks (Removed rows don't count).
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 5: Persona frontmatter tools validation ---"
check5_pass=true
BASELINE="Read Write Edit Glob Grep Bash"
# Active-table rows only, built once; header, separator and _(none)_ rows are harmless.
active_rows=$(awk '/^## Active exceptions/{a=1;next} /^## /{a=0} a && /^\|/' "$EXCEPTIONS_FILE" 2>/dev/null)

for fpath in "$AGENTS_DIR"/*.md; do
    fname=$(basename "$fpath")
    [[ "$fname" == "CLAUDE.md" || "$fname" == "AGENTS.md" ]] && continue  # folder-tier CLAUDE.md/AGENTS.md is not a persona (Folder-Tier CLAUDE.md SOP)

    # Extract YAML frontmatter: content between first and second ---
    # Use awk to capture only the first ---…--- block (stops at second ---)
    # Strip a trailing \r first so CRLF files match the fence and list markers
    # identically to LF files — correctness must not depend on line endings.
    frontmatter=$(awk '
        { sub(/\r$/, "") }
        /^---$/ { count++; if (count == 2) exit; next }
        count == 1 { print }
    ' "$fpath")

    # Extract only lines under the tools: key until next non-list line
    # (handles both "tools: [A, B]" and list-form "  - Tool")
    tools_section=$(echo "$frontmatter" | awk '
        { sub(/\r$/, "") }
        /^tools:/ { in_tools=1; line=$0; sub(/^tools:[ \t]*/, "", line); gsub(/[\[\]]/, "", line); gsub(/,/, "\n", line); if (line != "") print line; next }
        in_tools && /^  - / { sub(/^  - /, ""); print; next }
        in_tools && /^[a-zA-Z]/ { exit }
        in_tools && /^\[/ { gsub(/[\[\]]/, ""); gsub(/,/, "\n"); print; exit }
    ')

    # Normalise: split comma-separated or newline-separated values.
    # POSIX [[:space:]] — NOT [ \t], which on BSD/macOS sed is the literal
    # character class {space, backslash, t} and strips a trailing 't'
    # (e.g. "Edit" -> "Edi").
    tool_list=$(echo "$tools_section" | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$')

    # Loud-fail (Odin/Checkpoint A corr #4): a persona whose frontmatter or
    # tools: extraction comes back empty is a parser/file problem, not a
    # clean pass. Silent success here is exactly what hid the CRLF bug.
    if [ -z "$frontmatter" ]; then
        fail "$fname: no YAML frontmatter block parsed — file malformed or missing --- fences"
        check5_pass=false
        continue
    fi

    if ! echo "$frontmatter" | grep -q '^tools:'; then
        fail "$fname: no 'tools:' key in frontmatter — every persona must declare the explicit tool baseline (Read Write Edit Glob Grep Bash); absent key means inherit-all, which the tool-exceptions audit disallows"
        check5_pass=false
        continue
    fi

    if [ -z "$tool_list" ]; then
        fail "$fname: 'tools:' key present but no tool entries extracted — check list formatting"
        check5_pass=false
        continue
    fi

    while IFS= read -r tool; do
        [[ -z "$tool" ]] && continue

        # FAIL if Agent or Task appears in any form (Odin correction 5, plan 224)
        if echo "$tool" | grep -qE '^["'\'']?(Agent|Task)([^A-Za-z0-9_]|$)'; then
            fail "$fname: '$tool' found in frontmatter tools: (depth-1 invariant: no Agent/Task in any form)"
            check5_pass=false
            continue
        fi

        # FAIL if tool is outside baseline with no Active row naming stem + tool
        if ! echo "$BASELINE" | grep -qw "$tool"; then
            if echo "$active_rows" | awk -F'|' -v s="\`${fname%.md}\`" -v t="\`$tool\`" 'index($2,s)&&index($3,t){f=1} END{exit !f}'; then
                : # exception registered — silent pass
            else
                fail "$fname: non-baseline tool '$tool' has no Active row in tool-exceptions.md naming stem '${fname%.md}' and the tool"
                check5_pass=false
            fi
        fi
    done < <(echo "$tool_list")
done

$check5_pass && pass "All persona frontmatter tools are within baseline (no Agent/Task, no unregistered extras)"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 6 — internal markdown links resolve to existing files
#
# Sources: AGENTS.md (root and folder-tier; Resources/SOPs/AGENTS.md via the SOP
# glob), Vault/Rules/all-agents.md, README.md, CHANGELOG.md, Vault/README.md, Resources/SOPs/*.md,
# .claude/skills/**/*.md, .claude/agents/*.md (top-level), Resources/Onboarding/**/*.md
# Extract ](relative/path) links, URL-decode %20→space.
# Skip http/https/mailto and pure-anchor (#…) links.
# Lines inside fenced code blocks (``` or ~~~) are skipped before extraction —
# illustrative markdown-template examples (e.g. write-a-skill's SKILL.md
# template) are not real links and must not false-positive as broken.
#
# Odin correction 7: resolve by STRING manipulation only — no readlink -f / realpath.
# Use -E regex only, never -P.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 6: Internal markdown links resolve ---"
check6_pass=true

# We need check6_pass to propagate — run the link check collecting failures
link_failures=0

check_links_file() {
    local source_file="$1"
    local source_dir="${source_file%/*}"
    [ "$source_dir" = "$source_file" ] && source_dir="."

    awk '
        /^[[:space:]]*(```|~~~)/ { in_fence = !in_fence; next }
        !in_fence { print }
    ' "$source_file" 2>/dev/null | grep -Eo '\]\([^)]+\)' | sed 's/^](//' | sed 's/)$//' | while IFS= read -r raw_target; do
        case "$raw_target" in
            http://*|https://*|mailto:*) continue ;;
            \#*) continue ;;
        esac

        target="${raw_target%%#*}"
        [ -z "$target" ] && continue
        target="${target//%20/ }"

        if [ "${target:0:1}" = "/" ]; then
            resolved="$PROJECT_ROOT$target"
        else
            resolved="$source_dir/$target"
        fi

        # Normalise double slashes
        while [[ "$resolved" == *//* ]]; do
            resolved="${resolved//\/\///}"
        done

        if [ ! -e "$resolved" ]; then
            echo "BROKEN:$(basename "$source_file"):$raw_target"
        fi
    done
}

link_check_sources=(
    "$PROJECT_ROOT/AGENTS.md"
    "$PROJECT_ROOT/Vault/Rules/all-agents.md"
    "$PROJECT_ROOT/Vault/Memory/AGENTS.md"
    "$PROJECT_ROOT/Projects/Template/03 Deliverables/AGENTS.md"
    "$PROJECT_ROOT/README.md"
    "$PROJECT_ROOT/CHANGELOG.md"
    "$PROJECT_ROOT/Vault/README.md"
)
# Add all SOPs
while IFS= read -r -d '' sop; do
    link_check_sources+=("$sop")
done < <(find "$PROJECT_ROOT/Resources/SOPs" -name "*.md" -print0 2>/dev/null)
# Add all skill files (any depth)
while IFS= read -r -d '' skl; do
    link_check_sources+=("$skl")
done < <(find "$PROJECT_ROOT/.claude/skills" -name "*.md" -print0 2>/dev/null)
# Add top-level agent (persona) files
while IFS= read -r -d '' agt; do
    link_check_sources+=("$agt")
done < <(find "$PROJECT_ROOT/.claude/agents" -maxdepth 1 -name "*.md" -print0 2>/dev/null)
# Add all onboarding files
while IFS= read -r -d '' onb; do
    link_check_sources+=("$onb")
done < <(find "$PROJECT_ROOT/Resources/Onboarding" -name "*.md" -print0 2>/dev/null)
# Add slash-command files
while IFS= read -r -d '' cmd; do
    link_check_sources+=("$cmd")
done < <(find "$PROJECT_ROOT/.claude/commands" -name "*.md" -print0 2>/dev/null)

for src in "${link_check_sources[@]}"; do
    [ -f "$src" ] || continue
    broken_list=$(check_links_file "$src")
    if [ -n "$broken_list" ]; then
        while IFS= read -r broken_line; do
            IFS=: read -r _ src_name link_path <<< "$broken_line"
            fail "Broken link in $src_name: '$link_path'"
            check6_pass=false
        done < <(echo "$broken_list")
    fi
done

$check6_pass && pass "All internal markdown links resolve"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 7 — doc counts match README assertions
#
# Live agent count: ls .claude/agents/*.md | wc -l → expect 28
# Live skill count: find .claude/skills -maxdepth 1 -mindepth 1 -type d | wc -l → expect 35
#
# Odin correction 6: target ONLY the numeric assertion in README.md (the line with
# "N reusable skill modules") — not the prose mention around line 58.
# Count reconciled at 24 via #144/#145; 25 with prompt-review, 26 with review-claudemd (2026-07-06); 27 with fast-path (2026-07-09); 28 with story-bible-builder (2026-07-14); 29 with character-builder (2026-08-04); 30 with wait-what (2026-08-14); 31 with chat (2026-09-01); 32 with code-quality-review (2026-10-14); 33 with diagnosing-bugs (2026-10-14); 34 with writing-for-agents (2026-10-15).
#
# EXPECTED_* below are a deliberate tripwire, not redundancy: adding or removing
# a skill or persona must consciously touch this file, README.md, and the docs
# together. Do not replace with live-derived counts. (Audit 2026-07-05, Senior
# Adviser ruling.)
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 7: Doc counts match README assertions ---"
check7_pass=true

EXPECTED_AGENT_COUNT=28
EXPECTED_SKILL_COUNT=35

# Live counts
live_agent_count=$(ls "$AGENTS_DIR"/*.md 2>/dev/null | grep -Ecv '/(CLAUDE|AGENTS)\.md$' | tr -d ' ')
live_skill_count=$(find "$PROJECT_ROOT/.claude/skills" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')

# Check agent count expectation
if [ "$live_agent_count" -ne "$EXPECTED_AGENT_COUNT" ]; then
    fail "Live agent count is $live_agent_count, expected $EXPECTED_AGENT_COUNT"
    check7_pass=false
fi

# Check skill count expectation
if [ "$live_skill_count" -ne "$EXPECTED_SKILL_COUNT" ]; then
    fail "Live skill count is $live_skill_count, expected $EXPECTED_SKILL_COUNT"
    check7_pass=false
fi

# README.md: grep the numeric skill-count assertion (repo-layout block, line ~165)
# Odin correction 6: match only the specific line with a number + "reusable skill modules"
# NOT the prose mention at line ~58.
# Use grep without -n so the output is the raw line (no line-number prefix to confuse extraction).
readme_skill_line=$(grep -E '[0-9]+ reusable skill modules' "$PROJECT_ROOT/README.md" 2>/dev/null | head -1)
if [ -n "$readme_skill_line" ]; then
    readme_skill_num=$(echo "$readme_skill_line" | grep -Eo '[0-9]+' | head -1)
    if [ "$readme_skill_num" != "$live_skill_count" ]; then
        fail "README.md asserts $readme_skill_num skill modules, disk has $live_skill_count (README needs updating — plan 008)"
        check7_pass=false
    fi
else
    warn "Could not find a numeric skill-count assertion ('N reusable skill modules') in README.md"
fi

# skills/README.md: no numeric assertion line present currently — skip gracefully.

# README.md: grep the agent count assertion (the line with "N team members")
readme_agent_line=$(grep -E '[0-9]+ team members' "$PROJECT_ROOT/README.md" 2>/dev/null | head -1)
if [ -n "$readme_agent_line" ]; then
    readme_agent_num=$(echo "$readme_agent_line" | grep -Eo '[0-9]+' | head -1)
    if [ "$readme_agent_num" != "$live_agent_count" ]; then
        fail "README.md asserts $readme_agent_num team members, disk has $live_agent_count"
        check7_pass=false
    fi
fi

$check7_pass && pass "Doc counts match README assertions"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 8 — required seed files present
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 8: Required seed files present ---"
check8_pass=true

seed_files=(
    "$PROJECT_ROOT/Vault/Memory/context.example.md"
    "$PROJECT_ROOT/Resources/Onboarding/Notes.example.md"
    "$PROJECT_ROOT/Vault/Memory/MEMORY.md"
    "$PROJECT_ROOT/Vault/Memory/theme-name-map.md"
    "$PROJECT_ROOT/Projects/Template/HISTORY.md"
    "$PROJECT_ROOT/Projects/Template/CONTEXT.md"
    "$PROJECT_ROOT/Projects/Template/README.md"
    "$PROJECT_ROOT/Chats/README.md"  # sole tracked file under Chats/ — its loss removes the directory from clones
)

for sf in "${seed_files[@]}"; do
    if [ -f "$sf" ]; then
        : # present — silent
    else
        fail "Seed file missing: $sf"
        check8_pass=false
    fi
done

$check8_pass && pass "All required seed files present"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 9 — reference integrity: settings.json script paths + command files
#
# (a) Every .claude/…/*.sh path embedded in .claude/settings.json "command"
#     strings (hooks and statusLine alike) must exist relative to repo root.
#     A renamed hook otherwise fails silently at session start — the same
#     silent-failure class as the #98 CRLF bug. → FAIL
# (b) Every `/name` prose reference in AGENTS.md, Vault/Rules/all-agents.md and .claude/hooks/*.sh should
#     resolve to .claude/commands/<name>.md, a .claude/skills/<name>/ dir, or a
#     known built-in. → WARN only (prose legitimately names plugin skills).
# (c) Every .claude/commands/*.md must open with a YAML frontmatter block
#     carrying a 'description:' key, or the command lands in the `/` picker with
#     no hint of what it does — the same ERROR treatment Check 16 gives
#     output-styles (plan 127). 'argument-hint:' is optional, so unchecked.
#     → FAIL
#
# grep -o over the JSON matches repo style; -E only, never -P.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 9: Reference integrity (settings.json scripts + command files) ---"
check9_pass=true
SETTINGS_FILE="$PROJECT_ROOT/.claude/settings.json"

if [ ! -f "$SETTINGS_FILE" ]; then
    fail ".claude/settings.json not found — cannot verify hook/statusLine script paths"
    check9_pass=false
else
    settings_script_paths=$(grep -Eo '\.claude/[A-Za-z0-9_./-]+\.sh' "$SETTINGS_FILE" | sort -u)

    # Loud-fail: zero extracted paths means the extraction pattern broke or the
    # hooks were removed — either way, not a clean pass (cf. Check 5's guard).
    if [ -z "$settings_script_paths" ]; then
        fail "No .claude/*.sh script paths extracted from settings.json — extraction pattern broken or hooks removed"
        check9_pass=false
    fi

    while IFS= read -r script_path; do
        [ -z "$script_path" ] && continue
        if [ ! -f "$PROJECT_ROOT/$script_path" ]; then
            fail "settings.json references missing script: $script_path"
            check9_pass=false
        fi
    done < <(echo "$settings_script_paths")
fi

# Leg (c): command-file frontmatter. The awk extraction below reads any `---`
# pair as a frontmatter block, so guard on the first line being a fence first —
# a body hrule pair would otherwise pass a frontmatter-less file.
for cmd_md in "$PROJECT_ROOT/.claude/commands/"*.md; do
    [ -f "$cmd_md" ] || continue
    cmd_name=$(basename "$cmd_md" .md)

    if [ "$(head -1 "$cmd_md" | tr -d '\r')" != "---" ]; then
        fail "/$cmd_name: no YAML frontmatter block — command file must open with a --- fence"
        check9_pass=false
        continue
    fi

    # Same CRLF-proof first-frontmatter-block extraction as Check 5/10/11
    cmd_frontmatter=$(awk '
        { sub(/\r$/, "") }
        /^---$/ { count++; if (count == 2) exit; next }
        count == 1 { print }
    ' "$cmd_md")

    if ! echo "$cmd_frontmatter" | grep -q '^description:'; then
        fail "/$cmd_name: no 'description:' key in command frontmatter"
        check9_pass=false
    fi
done

$check9_pass && pass "All settings.json script references resolve and all command files carry description: frontmatter"

# WARN pass: `/name` prose references in AGENTS.md, Vault/Rules/all-agents.md and hook scripts
BUILTIN_COMMANDS="clear model config context usage fast"
command_refs=$(grep -Eho '`/[a-z][a-z0-9-]+`' "$PROJECT_ROOT/AGENTS.md" \
    "$PROJECT_ROOT/Vault/Rules/all-agents.md" \
    "$PROJECT_ROOT/.claude/hooks/"*.sh 2>/dev/null | sed 's/`//g; s|^/||' | sort -u)
while IFS= read -r cmd; do
    [ -z "$cmd" ] && continue
    echo "$BUILTIN_COMMANDS" | grep -qw "$cmd" && continue
    [ -f "$PROJECT_ROOT/.claude/commands/$cmd.md" ] && continue
    [ -d "$PROJECT_ROOT/.claude/skills/$cmd" ] && continue
    warn "Prose reference '/$cmd' has no .claude/commands/$cmd.md and is not a built-in or local skill (non-fatal)"
done < <(echo "$command_refs")
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 10 — persona model: pins match documented tiers
#
# Allowed set per Persona Template SOP § Model assignment (post-plan-012).
# Frontmatter extraction reuses Check 5's CRLF-proof awk idiom.
#
# FABLE_PIN_COUNT and OPUS55_PIN_COUNT are deliberate hire/revert tripwires
# (same pattern as Check 7's EXPECTED_* constants): any Fable or Opus 5.5
# promotion/revert must consciously update whichever constant's pin count
# changed — one may move without the other, as the 13/08/2026 re-tier did.
# See the tier table in the Persona Template SOP.
# claude-opus-4-8 is retired from the roster (Fable 5 migration, 25/07/2026):
# it is NOT in ALLOWED_MODELS, so any opus-4-8 pin fails as "undocumented".
# claude-opus-5 is retired the same way (Opus 5.5 swap, 23/09/2026): it is NOT
# in ALLOWED_MODELS either, so any opus-5 pin now fails as "undocumented".
# 27 personas pin claude-opus-5-5: the Judgement six, the 20 Production
# personas (moved from claude-sonnet-5 in the 13/08/2026 roster re-tier) and
# Quinn (back from claude-fable-5-2 on 12/11/2026 by user ruling).
# Both gatekeepers pinned claude-fable-5-2 from 10/11/2026 by user ruling, which
# accepts that Team Standard seats need usage credits for Fable (reversing
# Odin's 14/10/2026 move from claude-fable-5-1 to claude-opus-5-5; Quinn had
# been on Opus since 13/08/2026). Since 12/11/2026 Odin is alone on
# claude-fable-5-2. claude-sonnet-5 stays in ALLOWED_MODELS as the documented
# revert target for the Opus tiers; claude-opus-5-5 at xhigh is the documented
# revert target for Odin only.
#
# effort: is also validated here. The Gatekeeper tier is defined by gatekeeping
# authority G=5 in the Persona Template SOP tier table, not by a pin; model and
# effort are set per gatekeeper, and FABLE_PIN_COUNT is a tripwire for Fable
# pins only. Among the Opus tiers, effort is the tier discriminator since the
# 13/08/2026 re-tier (model: pins no longer differ by tier there), except that
# Quinn shares the Judgement six's opus-5-5 + high frontmatter since 12/11/2026,
# so only the tier table marks Quinn as a Gatekeeper. The
# XHIGH_EFFORT_COUNT/HIGH_EFFORT_COUNT/MEDIUM_EFFORT_COUNT tripwires follow the
# same FABLE_PIN_COUNT/OPUS55_PIN_COUNT WARN-not-FAIL pattern above.
# Effort re-tune, 23/09/2026: the ladder was calibrated on Opus 5, and the Opus
# 5.5 launch page (22/09/2026) reports that 5.5 defaults to medium effort and at
# that setting beats Opus 5 at max on Terminal-Bench for roughly a fifth of the
# cost — so Production dropped high → medium (20), the Judgement six dropped
# xhigh → high (6), and Quinn held xhigh (1) while Odin stayed high on Fable.
# Odin's move to Opus 5.5, 14/10/2026: Odin joins Quinn at xhigh (2), and high
# is now the Judgement six alone (6).
# Gatekeepers to claude-fable-5-2, 10/11/2026: Odin stays xhigh (1), Quinn
# drops xhigh → medium by user ruling (medium 21), high unchanged (6).
# Odin to high and Quinn to claude-opus-5-5 at high, 12/11/2026 by user ruling:
# xhigh 0, high 8 (Judgement six + both gatekeepers), medium 20.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 10: Persona model pins match documented tiers ---"
check10_pass=true
ALLOWED_MODELS="claude-sonnet-5 claude-opus-5-5 claude-fable-5-2"  # claude-opus-5 → claude-opus-5-5 and Opus 5 retired (23/09/2026); claude-fable-5-2 replaced claude-fable-5-1 when both gatekeepers moved to it (10/11/2026)
FABLE_PIN_COUNT=1  # Odin on claude-fable-5-2 (since 10/11/2026; Quinn back to claude-opus-5-5 12/11/2026); a clone reverting Odin to claude-opus-5-5 sets 0
OPUS55_PIN_COUNT=27  # Judgement six + the 20 Production personas + Quinn (rejoined 12/11/2026)
ALLOWED_EFFORTS="low medium high xhigh max"  # harness enum per Persona Template SOP § Model assignment
XHIGH_EFFORT_COUNT=0   # none (Quinn moved to medium 10/11/2026, Odin to high 12/11/2026)
HIGH_EFFORT_COUNT=8    # the Judgement six + Odin + Quinn (both 12/11/2026)
MEDIUM_EFFORT_COUNT=20  # the 20 Production personas (23/09/2026 re-tune; Quinn left medium 12/11/2026)
xhigh_effort_live=0
high_effort_live=0
medium_effort_live=0
fable_pin_live=0
opus55_pin_live=0

for fpath in "$AGENTS_DIR"/*.md; do
    fname=$(basename "$fpath")
    [[ "$fname" == "CLAUDE.md" || "$fname" == "AGENTS.md" ]] && continue  # folder-tier CLAUDE.md/AGENTS.md is not a persona (Folder-Tier CLAUDE.md SOP)

    # Same CRLF-proof first-frontmatter-block extraction as Check 5
    frontmatter=$(awk '
        { sub(/\r$/, "") }
        /^---$/ { count++; if (count == 2) exit; next }
        count == 1 { print }
    ' "$fpath")

    model_pin=$(echo "$frontmatter" | sed -n 's/^model:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]*$//')

    if [ -z "$model_pin" ]; then
        fail "$fname: no 'model:' pin in frontmatter — every persona must pin a documented tier"
        check10_pass=false
        continue
    fi

    # Exact whole-value match against the allowed set (no -w: pins contain hyphens)
    case " $ALLOWED_MODELS " in
        *" $model_pin "*) : ;;
        *)
            fail "$fname: model pin '$model_pin' not in documented tiers ($ALLOWED_MODELS) — typo or undocumented model"
            check10_pass=false
            ;;
    esac

    [ "$model_pin" = "claude-fable-5-2" ] && ((fable_pin_live++))
    [ "$model_pin" = "claude-opus-5-5" ] && ((opus55_pin_live++))

    effort_val=$(echo "$frontmatter" | sed -n 's/^effort:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]*$//')

    if [ -z "$effort_val" ]; then
        fail "$fname: no 'effort:' key in frontmatter — every persona carries an explicit effort: key (Persona Template SOP § Model assignment)"
        check10_pass=false
        continue
    fi

    case " $ALLOWED_EFFORTS " in
        *" $effort_val "*) : ;;
        *)
            fail "$fname: effort value '$effort_val' not in harness enum ($ALLOWED_EFFORTS) — typo or undocumented level"
            check10_pass=false
            ;;
    esac

    [ "$effort_val" = "xhigh" ] && ((xhigh_effort_live++))
    [ "$effort_val" = "high" ] && ((high_effort_live++))
    [ "$effort_val" = "medium" ] && ((medium_effort_live++))
done

if [ "$fable_pin_live" -ne "$FABLE_PIN_COUNT" ]; then
    warn "claude-fable-5-2 pin count is $fable_pin_live, tripwire expects $FABLE_PIN_COUNT — update FABLE_PIN_COUNT in this script on any Fable promotion/revert (that is its job)"
fi

if [ "$opus55_pin_live" -ne "$OPUS55_PIN_COUNT" ]; then
    warn "claude-opus-5-5 pin count is $opus55_pin_live, tripwire expects $OPUS55_PIN_COUNT — update OPUS55_PIN_COUNT in this script on any Opus 5.5 promotion/revert (that is its job)"
fi

if [ "$xhigh_effort_live" -ne "$XHIGH_EFFORT_COUNT" ]; then
    warn "effort: xhigh count is $xhigh_effort_live, tripwire expects $XHIGH_EFFORT_COUNT — update XHIGH_EFFORT_COUNT in this script on any Gatekeeper (Quinn or Odin) change (that is its job)"
fi

if [ "$high_effort_live" -ne "$HIGH_EFFORT_COUNT" ]; then
    warn "effort: high count is $high_effort_live, tripwire expects $HIGH_EFFORT_COUNT — update HIGH_EFFORT_COUNT in this script on any Judgement-tier or Gatekeeper effort change (that is its job)"
fi

if [ "$medium_effort_live" -ne "$MEDIUM_EFFORT_COUNT" ]; then
    warn "effort: medium count is $medium_effort_live, tripwire expects $MEDIUM_EFFORT_COUNT — update MEDIUM_EFFORT_COUNT in this script on any Production-tier change, default hire or Quinn effort change (that is its job)"
fi

$check10_pass && pass "All persona model pins and effort values match documented tiers"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 11 — skill manifest integrity
#
# Every .claude/skills/*/ dir must have a SKILL.md with 'name:' and
# 'description:' frontmatter keys, and the description must be within the
# 1024-char loader cap (plan 028 breached this once — cinema-worldbuilder-pro (now cinema-director)
# at 1195 chars — with no error anywhere; this check makes that class loud).
#
# Description may span multiple lines (YAML block/folded scalar or plain
# continuation) — continuation lines are joined with a single space before
# measuring length.
#
# Two quality tripwires ride along, both WARN (plan 127): a description under
# DESCRIPTION_MIN chars is too thin for the loader to route on, and a body under
# BODY_MIN chars is a stub the loader will still advertise. Neither trips today.
#
# Frontmatter extraction reuses Check 5/10's CRLF-proof awk idiom.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 11: Skill manifest integrity ---"
check11_pass=true
SKILLS_DIR="$PROJECT_ROOT/.claude/skills"
DESCRIPTION_CAP=1024
DESCRIPTION_MIN=40
BODY_MIN=200

for sdir in "$SKILLS_DIR"/*/; do
    sname=$(basename "$sdir")
    skill_md="$sdir/SKILL.md"

    if [ ! -f "$skill_md" ]; then
        fail "$sname: no SKILL.md"
        check11_pass=false
        continue
    fi

    # Same CRLF-proof first-frontmatter-block extraction as Check 5/10
    frontmatter=$(awk '
        { sub(/\r$/, "") }
        /^---$/ { count++; if (count == 2) exit; next }
        count == 1 { print }
    ' "$skill_md")

    if [ -z "$frontmatter" ]; then
        fail "$sname: no YAML frontmatter block parsed — SKILL.md malformed or missing --- fences"
        check11_pass=false
        continue
    fi

    if ! echo "$frontmatter" | grep -q '^name:'; then
        fail "$sname: no 'name:' key in SKILL.md frontmatter"
        check11_pass=false
    fi

    if ! echo "$frontmatter" | grep -q '^description:'; then
        fail "$sname: no 'description:' key in SKILL.md frontmatter"
        check11_pass=false
        continue
    fi

    # Join the description: line's value with any continuation lines (lines
    # until the next top-level 'key:' or end of frontmatter) into one string.
    description=$(echo "$frontmatter" | awk '
        /^description:/ { in_desc=1; line=$0; sub(/^description:[ \t]*/, "", line); buf=line; next }
        in_desc && /^[A-Za-z_-]+:/ { exit }
        in_desc { gsub(/^[ \t]+|[ \t]+$/, ""); if ($0 != "") buf = buf " " $0; next }
        END { print buf }
    ')

    desc_len=${#description}
    if [ "$desc_len" -gt "$DESCRIPTION_CAP" ]; then
        fail "$sname: description $desc_len chars exceeds the $DESCRIPTION_CAP-char loader cap"
        check11_pass=false
    fi

    if [ "$desc_len" -lt "$DESCRIPTION_MIN" ]; then
        warn "$sname: description $desc_len chars — too short to route on (< $DESCRIPTION_MIN)"
    fi

    # Body = everything after the closing --- fence, CRLF-stripped. Body hrules
    # are kept: the fence counter stops mattering once the frontmatter is past.
    body=$(awk '
        { sub(/\r$/, "") }
        fences >= 2 { print; next }
        /^---$/ { fences++ }
    ' "$skill_md")

    body_len=${#body}
    if [ "$body_len" -lt "$BODY_MIN" ]; then
        warn "$sname: body $body_len chars — looks like a stub (< $BODY_MIN)"
    fi

    # Decision 4 (2026-09-03): a description that declares itself an
    # explicit-invocation tool must carry disable-model-invocation: true.
    # One-directional on purpose — the key without the phrase is legitimate.
    if echo "$description" | grep -qF "Explicit invocation tool" && ! echo "$frontmatter" | grep -qE '^disable-model-invocation:[[:space:]]*true'; then
        fail "$sname: description declares explicit-invocation-only but frontmatter lacks disable-model-invocation: true"
        check11_pass=false
    fi
done

$check11_pass && pass "All $live_skill_count skills have SKILL.md, name/description frontmatter, descriptions within the 1024-char cap"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 12 — merged PRs (recent history) have a CHANGELOG.md entry
#
# CHANGELOG.md:3's own contract: "Each entry maps to a merged pull request."
# Merge style is squash-only, so every merged PR's number lands in a commit
# subject (conventional-commit style, e.g. "... (#209)"); this check reconciles
# the last 30 subjects on the current branch against CHANGELOG.md and WARNs on
# any non-exempt PR number that never made it in.
#
# CHANGELOG_EXEMPT_PRS is a maintained tripwire constant (same pattern as
# Check 7's EXPECTED_* and Check 10's FABLE_PIN_COUNT) pointing at CHANGELOG.md:3's
# own exemption clause — append to it deliberately, one PR at a time:
#   82, 100     — pure changelog-maintenance backfill PRs, named in CHANGELOG.md:3 itself.
#   184-199     — clone-local/non-template-facing era decisions, deliberately unlogged.
#   205         — drift-audit backfill PR (A1); the backfilled #201-#203 entries
#                 landed under their own numbers, so #205 (the backfill PR itself)
#                 is the pure-backfill exemption, same class as #82/#100.
#   222         — changelog backfill for #212–#219; pure-backfill class (#82/#100/#205).
#   228         — changelog backfill for #223–#227; pure-backfill class (#82/#100/#205).
#   234         — changelog backfill for #230–#232; pure-backfill class (#82/#100/#205).
#   253         — changelog backfill for #242–#248; pure-backfill class (#82/#100/#205).
#   257         — stranded same-plan entry, NOT a backfill: plan 064's own CHANGELOG
#                 entry (for #256) landed in a standalone PR because #256 (the code
#                 change) was squash-merged before the entry could be added as a
#                 second commit on #256's own branch. The timing rule below is
#                 meant to prevent this, but a squash-merge landing between
#                 approval and the entry commit can still produce the same result
#                 with nobody ignoring anything — a race, not negligence. #257 is
#                 exempted here so it doesn't masquerade as a genuine miss, not
#                 because the pattern is routine; a repeat is a cue to check for
#                 that race, not to widen this class.
#   269         — changelog backfill for #262; pure-backfill class (#82/#100/#205).
#   290         — changelog backfill for #289; pure-backfill class (#82/#100/#205).
#   310         — changelog backfill for #307; pure-backfill class (#82/#100/#205).
#   331         — changelog backfill for #329; pure-backfill class (#82/#100/#205).
#   379         — changelog backfill for #378; pure-backfill class (#82/#100/#205).
#
# Timing rule (the fix for #257's cause): a CHANGELOG entry must land on its own
# PR's branch — as a commit added after the PR number exists but before the
# squash-merge — never as a separate PR opened once the code PR has already
# merged. A PR's number is fixed at creation, not at merge; what the merge
# forecloses is further commits on that branch, which is what stranded #257's
# entry.
# The same timing applies to this constant: a pure-backfill PR must append its
# OWN number to CHANGELOG_EXEMPT_PRS as a commit on its own branch before the
# squash-merge — #269 and #290 each cost a follow-up edit because they did not.
#
# WARN, not FAIL: squash subject formats vary and the maintainer legitimately
# batches entries; this is a commit-time tripwire, not a hard gate.
#
# 30-commit lookback is deliberate: old unlogged pre-contract history must
# never start warning. Revisit only if warn noise appears on a quiet vault.
#
# Every git call in validate.sh must use `git -C "$PROJECT_ROOT"`: the
# validator never `cd`s, so a bare `git` asks whichever repo the shell is in.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 12: Merged PRs reconciled against CHANGELOG.md ---"

if ! git -C "$PROJECT_ROOT" rev-parse --git-dir >/dev/null 2>&1 || ! git -C "$PROJECT_ROOT" log -1 >/dev/null 2>&1; then
    warn "Check 12 skipped — not a usable git history"
else
    check12_pass=true
    CHANGELOG_EXEMPT_PRS="82 100 184 185 186 187 188 189 190 191 192 193 194 195 196 197 198 199 205 222 228 234 253 257 269 290 310 331 379"

    pr_numbers=$(git -C "$PROJECT_ROOT" log --format=%s -30 | grep -oE '#[0-9]+' | tr -d '#' | sort -un)

    for n in $pr_numbers; do
        case " $CHANGELOG_EXEMPT_PRS " in
            *" $n "*) continue ;;
        esac

        # Anchored on a real top-level entry line (^- ... (#NNN) at line end),
        # not a bare substring match — a #NNN mention inside unrelated prose
        # (e.g. another entry's own text, or CHANGELOG.md:3's contract
        # sentence) must not satisfy this check. This is the exact defect
        # that let #246 pass Check 12 silently before its backfill: the
        # digits appeared inside #251's entry text with no entry of its own.
        # LC_ALL=C and the trailing [[:space:]]* are both load-bearing, and
        # they are COUPLED — do not remove one and keep the other:
        #   - [[:space:]]* tolerates an invisible trailing space after
        #     (#NNN), which would otherwise defeat the $ anchor on an
        #     otherwise well-formed entry.
        #   - Adding [[:space:]]* also defeats grep's literal-suffix fast
        #     path, which is what made the plain (#NNN)$ form work here by
        #     accident. Without that fast path, MSYS grep under a UTF-8
        #     locale will not traverse 4-byte UTF-8 (emoji in an entry's
        #     text) with `.`, so a genuine entry stops matching. LC_ALL=C
        #     restores it. Measured on this file: 173 anchored matches
        #     under en_US.UTF-8 vs 176 under LC_ALL=C, the three missing
        #     being emoji-bearing entries for #102, #101 and #52.
        # Dropping LC_ALL=C as noise therefore reintroduces a false WARN
        # the moment such an entry falls inside the 30-commit lookback.
        if ! LC_ALL=C grep -qE "^- .*\(#$n\)[[:space:]]*$" "$PROJECT_ROOT/CHANGELOG.md"; then
            warn "PR #$n in recent history has no CHANGELOG entry (backfill it, or add to CHANGELOG_EXEMPT_PRS if it fits one of the exempt classes documented above)"
            check12_pass=false
        fi
    done

    $check12_pass && pass "All merged PRs in the last 30 commits are reconciled against CHANGELOG.md"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 13 — settings.json marketplaces reconciled against SETUP.md's
# accepted-risk table
#
# Motivating incident: SETUP.md's "Accepted risk — unpinned GitHub-sourced
# plugin marketplaces" section is the audit trail for third-party marketplace
# code, naming every GitHub-sourced marketplace in .claude/settings.json
# extraKnownMarketplaces plus its reviewed HEAD SHA. PR #230 removed the
# `impeccable` marketplace registration but SETUP.md kept naming it, while
# `higgsfield` (added by #172) was never added to SETUP.md at all — the doc
# drifted in both directions at once (F10, 2026-07-17 deep panel audit).
#
# Named-set reconciliation, not a count: a count check would have stayed
# green through this exact drift (one repo out, one in — count unchanged).
# This check diffs the actual repo slugs in both directions.
#
# WARN, not FAIL: same rationale as Check 12 — commit-time tripwire, not a
# hard gate; SETUP.md updates lag settings.json by design (maintainer review
# of a newly added marketplace's HEAD SHA takes time).
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 13: settings.json marketplaces reconciled against SETUP.md ---"

SETTINGS_FILE="$PROJECT_ROOT/.claude/settings.json"
SETUP_FILE="$PROJECT_ROOT/Resources/Onboarding/SETUP.md"

if ! command -v jq >/dev/null 2>&1 || [ ! -f "$SETTINGS_FILE" ]; then
    warn "Check 13 skipped — jq or settings.json unavailable"
else
    check13_pass=true

    settings_repos=$(jq -r '.extraKnownMarketplaces | to_entries[] | .value.source.repo // empty' "$SETTINGS_FILE" | tr -d '\r' | sort -u)

    for repo in $settings_repos; do
        if ! grep -qF "$repo" "$SETUP_FILE"; then
            warn "marketplace $repo in settings.json has no reviewed-SHA row in SETUP.md"
            check13_pass=false
        fi
    done

    setup_repos=$(grep -oE '^\| [A-Za-z0-9._-]+/[A-Za-z0-9._-]+ \|' "$SETUP_FILE" | sed -E 's/^\| (.*) \|$/\1/' | tr -d '\r')

    for repo in $setup_repos; do
        if ! printf '%s\n' "$settings_repos" | grep -qxF "$repo"; then
            warn "SETUP.md SHA table lists $repo but settings.json no longer registers it"
            check13_pass=false
        fi
    done

    $check13_pass && pass "settings.json marketplaces and SETUP.md accepted-risk table agree"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 14 — REQUIRED_KEYS plugin flags are all satisfiable
#
# F21(f), 2026-07-29 independent review: a tier2_plugin_<name> entry in
# session-start-onboarding.sh's REQUIRED_KEYS can never become true if the
# matching plugin is disabled in .claude/settings.json enabledPlugins — the
# onboarding block then re-fires every session forever. superpowers was
# exactly that from 17/07/2026 until plan 060 removed its entry; this check
# stops the next plugin disable from reintroducing the bug.
#
# Name mapping: tier2_plugin_<name> -> <name> with underscores turned to
# hyphens, matched against the plugin-name portion (before @) of each
# enabledPlugins key. Resolves every current entry cleanly.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 14: REQUIRED_KEYS plugin flags are all satisfiable ---"
check14_pass=true
HOOK_FILE="$PROJECT_ROOT/.claude/hooks/session-start-onboarding.sh"

if ! command -v jq >/dev/null 2>&1 || [ ! -f "$HOOK_FILE" ] || [ ! -f "$SETTINGS_FILE" ]; then
    warn "Check 14 skipped — jq, hook script, or settings.json unavailable"
else
    required_keys=$(grep -m1 '^REQUIRED_KEYS=' "$HOOK_FILE" | sed -E 's/^REQUIRED_KEYS="(.*)"$/\1/')

    # Loud-fail: no tier2_plugin_* key, or a value sed couldn't strip, means
    # the line moved, was renamed or was split — the loop below would then
    # check nothing and pass. Same guard shape as Check 18's zero-files guard.
    case "$required_keys" in
        REQUIRED_KEYS=*) check14_keys_ok=false ;;
        *) case " $required_keys " in
               *" tier2_plugin_"*) check14_keys_ok=true ;;
               *) check14_keys_ok=false ;;
           esac ;;
    esac
    if ! $check14_keys_ok; then
        fail "Check 14 found no tier2_plugin_* keys in REQUIRED_KEYS in ${HOOK_FILE#$PROJECT_ROOT/} — the line moved, was renamed or was split"
        check14_pass=false
    else
        for key in $required_keys; do
            case "$key" in
                tier2_plugin_*)
                    name=$(echo "${key#tier2_plugin_}" | tr '_' '-')
                    enabled=$(jq -r --arg n "$name" '.enabledPlugins | to_entries[] | select(.key | startswith($n + "@")) | .value' "$SETTINGS_FILE")
                    if [ -z "$enabled" ]; then
                        fail "REQUIRED_KEYS flag $key has no matching enabledPlugins entry (tried name '$name')"
                        check14_pass=false
                    elif [ "$enabled" != "true" ]; then
                        fail "REQUIRED_KEYS flag $key maps to a disabled plugin ($name@...) — this key can never become true and onboarding will re-fire every session"
                        check14_pass=false
                    fi
                    ;;
            esac
        done
    fi

    $check14_pass && pass "every REQUIRED_KEYS plugin flag maps to an enabled plugin"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 15 — context.md injected-size budget
#
# Vault/Memory/context.md is injected at every session start and carries a
# hard budget of 3,072 bytes comment-stripped (Memory Protocol SOP § Context
# budget & auto-archival; enforced at fold time by /memory-reconcile step 9).
# This check is the safety net for folds that skip step 9. The measurement
# below is the canonical one from memory-reconcile.md step 9 — do NOT swap in
# load-context.sh's perl, which also squeezes blank lines and measures lower.
# WARN, not FAIL: the file is git-ignored, machine-local state; a breach is a
# per-session token tax on this clone, not a template defect. Absent file =
# fresh clone before onboarding = normal, silently skipped.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 15: context.md injected-size budget ---"
CONTEXT_FILE="$PROJECT_ROOT/Vault/Memory/context.md"
CONTEXT_BUDGET_BYTES=3072

if [ ! -f "$CONTEXT_FILE" ]; then
    pass "Check 15 skipped — no local context.md (normal on a fresh clone)"
elif ! command -v perl >/dev/null 2>&1; then
    warn "Check 15 skipped — perl unavailable, injected size not measured"
else
    injected_bytes=$(perl -0777 -pe 's/<!--.*?-->//gs' "$CONTEXT_FILE" | wc -c | tr -d '[:space:]')
    if [ "$injected_bytes" -gt "$CONTEXT_BUDGET_BYTES" ]; then
        warn "context.md injects $injected_bytes bytes comment-stripped, budget is $CONTEXT_BUDGET_BYTES — run /memory-reconcile (step 9 demotes the oldest Project-context pointers)"
    else
        pass "context.md injected size $injected_bytes bytes is within the $CONTEXT_BUDGET_BYTES-byte budget"
    fi
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 16 — output-style manifest integrity
#
# Every .claude/output-styles/*.md must carry 'name:' and 'description:'
# frontmatter, and names must be unique — same class of guarantee Check 11
# gives skills. Mechanical only: no prose grading, no description-length cap
# (the 1024-char cap in Check 11 is a skill-loader constraint that does not
# transfer to styles).
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 16: Output-style manifest integrity ---"
STYLES_DIR="$PROJECT_ROOT/.claude/output-styles"
check16_pass=true

if [ ! -d "$STYLES_DIR" ]; then
    warn "Check 16 skipped — $STYLES_DIR missing (tracked directory; investigate)"
else
    style_names=""
    for fpath in "$STYLES_DIR"/*.md; do
        [ -e "$fpath" ] || continue
        fname=$(basename "$fpath")

        frontmatter=$(awk '
            { sub(/\r$/, "") }
            /^---$/ { count++; if (count == 2) exit; next }
            count == 1 { print }
        ' "$fpath")

        style_name=$(echo "$frontmatter" | sed -n 's/^name:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]*$//')
        style_desc=$(echo "$frontmatter" | sed -n 's/^description:[[:space:]]*//p' | head -1)

        if [ -z "$style_name" ]; then
            fail "$fname: no 'name:' in frontmatter — the style selector shows this name"
            check16_pass=false
        fi
        if [ -z "$style_desc" ]; then
            fail "$fname: no 'description:' in frontmatter"
            check16_pass=false
        fi

        if [ -n "$style_name" ]; then
            case " $style_names " in
                *" $style_name "*)
                    fail "$fname: duplicate style name '$style_name'"
                    check16_pass=false
                    ;;
            esac
            style_names="$style_names $style_name"
        fi
    done

    $check16_pass && pass "All output styles have name/description frontmatter and unique names"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 17 — Learn-page catalog exact-set parity with disk (LEARN_OMITTED)
#
# Resources/Learn/index.html's SLASH_COMMANDS array is a hand-curated operator
# catalog (.claude/skills/README.md § Learn page touchpoint) with no mechanical
# backstop until now — it has already drifted twice (plan 100, plan 101). This
# check compares three vault-local disk sets (skills, commands, output-styles)
# against the catalog, admitting a LEARN_OMITTED exclusions list for deliberate
# gaps — same pattern as Check 4's KNOWN_BENIGN_TOKENS (PR #297): every
# exclusion carries a written reason so a curated gap is a recorded decision,
# not silent drift.
#
# WARN-tier only: a curated catalog is not meant to exactly mirror disk (some
# skills are internal/meta, not operator-facing), so an unrecorded gap is a
# prompt to classify, not a build-breaking defect.
#
# Plugin-provided catalog entries (`plugin: true` in the array) have no
# vault-local disk counterpart by design (plan 100 removed their disk-backed
# siblings) and are excluded from the comparison entirely.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 17: Learn-page catalog exact-set parity (LEARN_OMITTED) ---"
LEARN_FILE="$PROJECT_ROOT/Resources/Learn/index.html"
COMMANDS_DIR="$PROJECT_ROOT/.claude/commands"

# LEARN_OMITTED — deliberate catalog/disk gaps, one reason each. Exact
# whole-line match only (grep -qxF against a newline list), same discipline as
# Check 4's KNOWN_BENIGN_TOKENS. Classified per the touchpoint rule's own
# standard: operator-facing belongs on the page, internal/meta is omitted.
# This list is where real drift could be laundered into "curated" silently —
# scrutinise additions here, don't just silence a WARN.
#   skill:brainstorming                  — auto-invoked pre-creative-work gate; not a surface an
#                                          operator types or asks for by name.
#   skill:dispatching-parallel-agents    — internal fan-out decision guide for the Orchestrator,
#                                          not operator-invoked.
#   skill:handoff                        — imported generic handoff skill; the vault's own
#                                          /handoff-save and /handoff-load commands (already
#                                          catalogued) are the operator-facing surface for this.
#   skill:hyperframes-cli                — support skill behind hyperframes' dev loop; the
#                                          hyperframes catalog entry already names it directly.
#   skill:hyperframes-media               — support skill behind hyperframes' asset preprocessing;
#                                          same reasoning as hyperframes-cli.
#   skill:using-superpowers               — session-start meta-skill that establishes skill
#                                          discovery itself, not something invoked by name.
#   skill:verification-before-completion — internal pre-completion discipline, not operator-invoked.
#   skill:writing-plans                   — internal pre-implementation discipline, not
#                                          operator-invoked.
LEARN_OMITTED="skill:brainstorming
skill:dispatching-parallel-agents
skill:handoff
skill:hyperframes-cli
skill:hyperframes-media
skill:queue
skill:using-superpowers
skill:verification-before-completion
skill:writing-plans"

if [ ! -f "$LEARN_FILE" ]; then
    warn "Check 17 skipped — $LEARN_FILE missing (tracked file; investigate)"
else
    # Step 1: extract the catalog set (type:name pairs), excluding plugin-provided
    # entries. The '/?' is load-bearing — many entries have slash-less names
    # (e.g. find-skills, hyperframes, the AI-Cinema pipeline skills, both style
    # names); a slash-requiring pattern silently drops them.
    learn_entries=$(sed -n '/^const SLASH_COMMANDS = \[/,/^\];/p' "$LEARN_FILE" \
        | grep -v 'plugin: true' \
        | grep -oE '\{ name: "/?[^"]*", type: "[^"]*"' \
        | sed -E 's|\{ name: "/?([^"]*)", type: "([^"]*)"|\2:\1|')

    # Step 2: build the disk set (newline-separated, matching learn_entries'
    # shape — no arrays, no mapfile, Bash 3.2 / Git Bash safe).
    disk_entries=""
    for sdir in "$SKILLS_DIR"/*/; do
        [ -d "$sdir" ] || continue
        sname=$(basename "$sdir")
        [ -f "$sdir/SKILL.md" ] || continue  # defensive — no skill lacks one today
        disk_entries="${disk_entries}skill:$sname"$'\n'
    done
    for fpath in "$COMMANDS_DIR"/*.md; do
        [ -e "$fpath" ] || continue
        cname=$(basename "$fpath" .md)
        disk_entries="${disk_entries}command:$cname"$'\n'
    done
    for fpath in "$STYLES_DIR"/*.md; do
        [ -e "$fpath" ] || continue
        # The page names styles by their frontmatter 'name:' value verbatim
        # (e.g. "ELI5", "ASD-STE100") — not the filename, not lowercased.
        # Confirmed against the two live style entries before writing this.
        # Reuses Check 16's frontmatter-extraction awk pattern.
        frontmatter=$(awk '
            { sub(/\r$/, "") }
            /^---$/ { count++; if (count == 2) exit; next }
            count == 1 { print }
        ' "$fpath")
        style_name=$(echo "$frontmatter" | sed -n 's/^name:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]*$//')
        [ -n "$style_name" ] || continue
        disk_entries="${disk_entries}style:$style_name"$'\n'
    done

    # Step 3: three-way comparison.
    check17_pass=true

    while IFS= read -r entry; do
        [ -n "$entry" ] || continue
        echo "$learn_entries" | grep -qxF "$entry" && continue  # on the page — fine
        echo "$LEARN_OMITTED" | grep -qxF "$entry" && continue  # deliberately omitted, with a reason above
        warn "$entry exists on disk but is neither on the Learn page nor in LEARN_OMITTED"
        check17_pass=false
    done <<< "$disk_entries"

    while IFS= read -r entry; do
        [ -n "$entry" ] || continue
        echo "$disk_entries" | grep -qxF "$entry" && continue
        warn "Learn page lists $entry which no longer exists on disk"
        check17_pass=false
    done <<< "$learn_entries"

    while IFS= read -r entry; do
        [ -n "$entry" ] || continue
        if ! echo "$disk_entries" | grep -qxF "$entry"; then
            warn "LEARN_OMITTED entry $entry no longer exists on disk — prune it"
            check17_pass=false
        fi
        if echo "$learn_entries" | grep -qxF "$entry"; then
            warn "LEARN_OMITTED entry $entry is also on the Learn page — contradiction, remove one"
            check17_pass=false
        fi
    done <<< "$LEARN_OMITTED"

    # LAST_SYNCED leg: the Learn page's stamp must track the file's own last
    # commit — same "skip the leg if git is unusable" guard as Check 12.
    if ! git -C "$PROJECT_ROOT" rev-parse --git-dir >/dev/null 2>&1 || ! git -C "$PROJECT_ROOT" log -1 >/dev/null 2>&1; then
        warn "Check 17 LAST_SYNCED leg skipped — not a usable git history"
    else
        learn_last_synced=$(sed -n 's/^const LAST_SYNCED = "\([0-9-]*\)".*/\1/p' "$LEARN_FILE" | head -1)
        learn_last_commit=$(git -C "$PROJECT_ROOT" log -1 --format=%ad --date=short -- "$LEARN_FILE")
        if [ -z "$learn_last_synced" ]; then
            warn "Learn page LAST_SYNCED stamp not found — the 'const LAST_SYNCED = \"YYYY-MM-DD\"' anchor moved or was removed"
            check17_pass=false
        elif [ -n "$learn_last_commit" ] && [ "$learn_last_synced" != "$learn_last_commit" ]; then
            warn "Learn page LAST_SYNCED ($learn_last_synced) ≠ last commit touching it ($learn_last_commit) — re-sync the stamp"
            check17_pass=false
        fi
    fi

    # Summary-count leg: the page's own "NN entries across N categories" line
    # must match the live SLASH_COMMANDS array count (this INCLUDES
    # plugin: true rows — the page's own number does).
    learn_summary_count=$(sed -n 's/.*<span>\([0-9]*\) entries across.*/\1/p' "$LEARN_FILE" | head -1)
    learn_live_count=$(sed -n '/^const SLASH_COMMANDS = \[/,/^\];/p' "$LEARN_FILE" | grep -c '{ name: "')
    if [ -z "$learn_summary_count" ]; then
        warn "Learn page summary line not found — the '<span>NN entries across' anchor moved or was removed"
        check17_pass=false
    elif [ "$learn_summary_count" != "$learn_live_count" ]; then
        warn "Learn page summary count ($learn_summary_count) ≠ live SLASH_COMMANDS entry count ($learn_live_count)"
        check17_pass=false
    fi

    $check17_pass && pass "Learn page catalog and disk (skills/commands/output-styles) agree, modulo LEARN_OMITTED"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 18 — shell script fails bash -n syntax parse
#
# Seven hooks run bash at session start; a syntax error in read-guard.sh exits 2
# = PreToolUse block, killing every Read/Grep/Glob in every session, and the
# other six fail open silently — yet until now no check parsed any shell
# script (bash -n was re-run by hand each plan generation). FAIL-tier:
# .githooks/pre-commit swallows the validator's exit in hook mode (WARN mode,
# || true), but CLI/CI use exits 1, and a syntax-broken script is a
# session-killing defect class, not an advisory one.
#
# validate.sh never `cd`s, so every glob below is prefixed with
# "$PROJECT_ROOT/" — a relative glob run from another cwd would silently
# yield zero files and a false FAIL.
#
# Skill scripts (.claude/skills/*/scripts/*.sh) and test scripts
# (Vault/Scripts/tests/*.sh) are in the set too: they run by hand or from a
# skill, so a syntax error there would otherwise ship unnoticed.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 18: Shell scripts parse with bash -n ---"
check18_pass=true
check18_file_count=0

for f in "$PROJECT_ROOT"/.claude/*.sh "$PROJECT_ROOT"/.claude/hooks/*.sh "$PROJECT_ROOT"/Vault/Scripts/*.sh "$PROJECT_ROOT"/Vault/Scripts/lib/*.sh "$PROJECT_ROOT"/Vault/Scripts/tests/*.sh "$PROJECT_ROOT"/.claude/skills/*/scripts/*.sh "$PROJECT_ROOT"/.githooks/pre-commit "$PROJECT_ROOT"/.githooks/pre-push "$PROJECT_ROOT"/install.sh; do
    [ -e "$f" ] || continue
    check18_file_count=$((check18_file_count + 1))
    if ! syntax_err=$(bash -n "$f" 2>&1); then
        fail "shell syntax error in ${f#$PROJECT_ROOT/}: $(echo "$syntax_err" | head -1)"
        check18_pass=false
    fi
done

# Loud-fail: zero files scanned means the glob set broke (moved directory,
# typo) or every entry point vanished — same guard shape as Check 9's
# zero-extracted-paths guard.
if [ "$check18_file_count" -eq 0 ]; then
    fail "No shell entry points found to syntax-check — glob set broken or scripts removed"
    check18_pass=false
fi

$check18_pass && pass "All $check18_file_count shell entry points parse cleanly with bash -n"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 19 — Learn cheat-sheet Markdown/HTML twin: a structural leg differs
#
# Resources/Learn/prompt-formula-cheat-sheet.md and its hand-maintained HTML
# twin drifted silently from 06/07/2026 (#156 added tips to the Markdown that
# the HTML's 12/07/2026 restyle, #188, never carried) until plan 124 re-synced
# them by hand on 04/09/2026 (three missing tips, one missing checklist hint;
# PR #322). Check 17 covers
# Resources/Learn/index.html only. This check extracts six structural legs
# from each side, normalises inline markup (backticks vs <code>, & vs &amp;),
# and diffs them: slot names, example headers, bold lead-ins (effort bullets +
# micro-tips), checklist questions, template line counts (Markdown blockquote,
# HTML callout, TEMPLATE_TEXT), and section counts (## vs <h2>). Body prose is
# not compared — that stays a review-time discipline; the lead-in list is the
# cheap, exact signal that a tip was added, removed, or renamed on one side.
#
# WARN-tier: page content drift is a prompt to re-sync, not a session-killing
# defect. Empty extraction on either side is also a WARN — an anchor moved.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 19: Learn cheat-sheet Markdown/HTML twin parity ---"
CS_MD="$PROJECT_ROOT/Resources/Learn/prompt-formula-cheat-sheet.md"
CS_HTML="$PROJECT_ROOT/Resources/Learn/prompt-formula-cheat-sheet.html"
if [ ! -f "$CS_MD" ] || [ ! -f "$CS_HTML" ]; then
    warn "Check 19 skipped — twin file missing (${CS_MD#$PROJECT_ROOT/} / ${CS_HTML#$PROJECT_ROOT/}; tracked files, investigate)"
else
    check19_pass=true
    # Normalise inline markup so the two extractions compare as plain text:
    # Markdown drops backticks; HTML drops <code></code> and decodes &amp;.
    cs_md_norm()   { sed 's/`//g'; }
    cs_html_norm() { sed -e 's/<\/\{0,1\}code>//g' -e 's/&amp;/\&/g'; }

    # Leg 1: slot names (formula table, column 2)
    cs_md_slots=$(sed -n 's/^| [0-9] | \*\*\(.*\)\*\* |.*/\1/p' "$CS_MD" | cs_md_norm)
    cs_html_slots=$(sed -n 's/^ *<td><strong>\(.*\)<\/strong><\/td>$/\1/p' "$CS_HTML" | cs_html_norm)
    # Leg 2: example card headers
    cs_md_examples=$(sed -n 's/^### \(.*\)$/\1/p' "$CS_MD")
    cs_html_examples=$(sed -n 's/.*cs-example-card__header">\(.*\)<\/div>.*/\1/p' "$CS_HTML")
    # Leg 3: bold lead-ins (effort bullets + micro-tips, document order)
    cs_md_leadins=$(sed -n 's/^- \*\*\(.*\)\*\* .*/\1/p' "$CS_MD" | cs_md_norm)
    cs_html_leadins=$(sed -n 's/^ *<li><span><strong>\(.*\)<\/strong> .*/\1/p' "$CS_HTML" | cs_html_norm)
    # Leg 4: checklist questions (text before the italic hint)
    cs_md_checks=$(sed -n 's/^- \[ \] \(.*\) \*(.*/\1/p' "$CS_MD" | cs_md_norm)
    cs_html_checks=$(sed -n 's/^ *<span>\(.*\)<span class="cs-checklist__hint">.*/\1/p' "$CS_HTML" | cs_html_norm)

    for cs_leg in slots examples leadins checks; do
        eval "cs_md_side=\$cs_md_$cs_leg"; eval "cs_html_side=\$cs_html_$cs_leg"
        if [ -z "$cs_md_side" ] || [ -z "$cs_html_side" ]; then
            warn "Check 19 $cs_leg leg extracted nothing (MD $(printf '%s' "$cs_md_side" | grep -c .), HTML $(printf '%s' "$cs_html_side" | grep -c .)) — an anchor moved; fix the extraction, don't silence it"
            check19_pass=false
        elif [ "$cs_md_side" != "$cs_html_side" ]; then
            cs_first_diff=$(diff <(printf '%s\n' "$cs_md_side") <(printf '%s\n' "$cs_html_side") | grep '^[<>]' | head -2 | tr '\n' ' ')
            warn "Learn cheat sheet $cs_leg differ between Markdown and HTML twin: $cs_first_diff"
            check19_pass=false
        fi
    done

    # Leg 5: template line count — Markdown blockquote lines, HTML callout <p>
    # lines, TEMPLATE_TEXT quoted lines (the "Copy template" payload).
    cs_md_tpl=$(awk '/^## Fill-in-the-Blank Template/{p=1;next} /^---/{if(p)exit} p&&/^> /' "$CS_MD" | grep -c .)
    cs_html_tpl=$(sed -n '/<div class="cs-template-callout">/,/<button/p' "$CS_HTML" | grep -c '^ *<p>')
    cs_js_tpl=$(sed -n '/var TEMPLATE_TEXT=\[/,/^ *\]/p' "$CS_HTML" | grep -c "^ *'")
    if [ "$cs_md_tpl" -eq 0 ] || [ "$cs_md_tpl" != "$cs_html_tpl" ] || [ "$cs_md_tpl" != "$cs_js_tpl" ]; then
        warn "Learn cheat sheet template line counts disagree — Markdown $cs_md_tpl, HTML callout $cs_html_tpl, TEMPLATE_TEXT $cs_js_tpl"
        check19_pass=false
    fi

    # Leg 6: section count (Markdown H2 vs HTML <h2>)
    cs_md_h2=$(grep -c '^## ' "$CS_MD")
    cs_html_h2=$(grep -c '<h2>' "$CS_HTML")
    if [ "$cs_md_h2" -eq 0 ] || [ "$cs_md_h2" != "$cs_html_h2" ]; then
        warn "Learn cheat sheet section counts disagree — Markdown ## $cs_md_h2, HTML <h2> $cs_html_h2"
        check19_pass=false
    fi

    $check19_pass && pass "Learn cheat sheet Markdown and HTML twin agree ($(printf '%s\n' "$cs_md_slots" | grep -c .) slots, $(printf '%s\n' "$cs_md_examples" | grep -c .) examples, $(printf '%s\n' "$cs_md_leadins" | grep -c .) lead-ins, $(printf '%s\n' "$cs_md_checks" | grep -c .) checklist items, $cs_md_tpl template lines, $cs_md_h2 sections)"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 20 — locale-severity sites out of lockstep
#
# Plan 120 (PR #323) put four files in lockstep on locale severity: the
# Output Locale SOP § QA severity table owns the rule; Vault/Rules/all-agents.md
# § Output Locale (moved from AGENTS.md by plan 228), QA Gate SOP § Locale check
# and Quinn's persona each carry a one-line
# summary and (the latter two) a "§ QA severity" pointer. Check 6 resolves
# ](…) links, not § pointers, so a renamed heading or a trimmed summary would
# pass every existing check. This pins: the owner heading exists once, the
# table still has exactly one FLAG row and one BLOCK row, each summary still
# says "compliance-sensitive" and a block word on its own line/section, and
# both pointers still name the owner section.
#
# WARN-tier: a wording drift is a prompt to re-read the four sites together,
# not a build-breaking defect.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 20: Locale-severity sites in lockstep ---"
OL_SOP="$PROJECT_ROOT/Resources/SOPs/Output Locale SOP.md"
QA_SOP="$PROJECT_ROOT/Resources/SOPs/QA Gate SOP.md"
QA_PERSONA="$PROJECT_ROOT/.claude/agents/qa-compliance-reviewer.md"
check20_pass=true
for f in "$OL_SOP" "$QA_SOP" "$QA_PERSONA" "$PROJECT_ROOT/Vault/Rules/all-agents.md"; do
    if [ ! -f "$f" ]; then
        warn "Check 20 skipped — ${f#$PROJECT_ROOT/} missing (tracked file; investigate)"
        check20_pass=false
    fi
done
if $check20_pass; then
    # Leg 1: the owner heading exists exactly once
    ol_heading_count=$(grep -c '^## QA severity' "$OL_SOP")
    if [ "$ol_heading_count" -ne 1 ]; then
        warn "Output Locale SOP '## QA severity' heading count is $ol_heading_count (expected 1) — the two '§ QA severity' pointers break"
        check20_pass=false
    fi
    # Leg 2: the owner table carries exactly one FLAG row and one BLOCK row
    ol_section=$(awk '/^## QA severity/{p=1;next} /^## /{p=0} p' "$OL_SOP")
    ol_flag_rows=$(printf '%s\n' "$ol_section" | grep -c '^| Prose does not match the declared locale | \*\*FLAG\*\*')
    ol_block_rows=$(printf '%s\n' "$ol_section" | grep -c '^| Locale error inside a compliance-sensitive claim.*| \*\*BLOCK\*\* |')
    if [ "$ol_flag_rows" -ne 1 ] || [ "$ol_block_rows" -ne 1 ]; then
        warn "Output Locale SOP § QA severity table shape changed (FLAG rows $ol_flag_rows, BLOCK rows $ol_block_rows; expected 1/1) — re-read the three summaries"
        check20_pass=false
    fi
    # Leg 3: the three summaries each carry the carve-out AND a block word
    ls_claude_line=$(grep 'verifies against the declared locale' "$PROJECT_ROOT/Vault/Rules/all-agents.md")
    ls_qa_section=$(awk '/^## Locale check/{p=1;next} /^## /{p=0} p' "$QA_SOP")
    ls_persona_line=$(grep 'Locale check' "$QA_PERSONA")
    for ls_site in "all-agents.md § Output Locale|$ls_claude_line" "QA Gate SOP § Locale check|$ls_qa_section" "Quinn persona Locale check|$ls_persona_line"; do
        ls_name=${ls_site%%|*}; ls_text=${ls_site#*|}
        if [ -z "$ls_text" ]; then
            warn "Check 20: $ls_name anchor not found — the summary moved or its anchor wording changed"
            check20_pass=false
        elif ! printf '%s' "$ls_text" | grep -q 'compliance-sensitive' || ! printf '%s' "$ls_text" | grep -qi 'block'; then
            warn "$ls_name no longer states the compliance-sensitive block carve-out — out of lockstep with Output Locale SOP § QA severity"
            check20_pass=false
        fi
    done
    # Leg 4: the two pointers still name the owner section
    for ls_site in "QA Gate SOP|$QA_SOP" "Quinn persona|$QA_PERSONA"; do
        ls_name=${ls_site%%|*}; ls_file=${ls_site#*|}
        if ! grep -q '§ QA severity' "$ls_file"; then
            warn "$ls_name no longer points at Output Locale SOP § QA severity"
            check20_pass=false
        fi
    done
    $check20_pass && pass "Locale severity: owner table intact, three summaries carry the carve-out, both pointers resolve"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 21 — CLAUDE.md files are @AGENTS.md import stubs
#
# Instructions live in AGENTS.md; each root/folder-tier CLAUDE.md is a one-line
# `@AGENTS.md` import, because Claude Code only auto-reads AGENTS.md when no
# CLAUDE.md exists. Content drifting back into a stub would be read by Claude
# Code but missed by every AGENTS.md-reading check above (and by other agents).
# Exception: .claude/agents/CLAUDE.md stays a real instructions file.
# Root exception (plan 228): root CLAUDE.md is exactly `@Vault/Rules/all-agents.md`
# (shared rules every agent loads) and that file must be tracked; root AGENTS.md
# reaches the main session through .claude/hooks/load-orchestrator-rules.sh instead
# (Check 24). Folder-tier stubs keep the `@AGENTS.md` rule.
# Reverse leg: every tracked AGENTS.md has a tracked sibling CLAUDE.md stub.
#
# git ls-files, not find: Projects/ is git-ignored but Projects/Template/ is
# tracked, and a user's own project folders must not be scanned. Trailing
# newline and CR are ignored ($(…) strips the former, tr the latter).
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 21: CLAUDE.md files are @AGENTS.md stubs ---"
check21_pass=true
check21_file_count=0
check21_stubs=$'\n'  # newline-delimited set of tracked stub paths, for the reverse leg

while IFS= read -r -d '' stub_rel; do
    [ "$stub_rel" = ".claude/agents/CLAUDE.md" ] && continue
    check21_file_count=$((check21_file_count + 1))
    check21_stubs+="$stub_rel"$'\n'
    stub_dir=$(dirname "$stub_rel")
    if [ "$stub_rel" = "CLAUDE.md" ]; then
        if [ "$(tr -d '\r' < "$PROJECT_ROOT/CLAUDE.md")" != "@Vault/Rules/all-agents.md" ]; then
            fail "CLAUDE.md (root) is not exactly '@Vault/Rules/all-agents.md' — shared rules go in Vault/Rules/all-agents.md"
            check21_pass=false
        fi
        if [ -z "$(git -C "$PROJECT_ROOT" ls-files -- 'Vault/Rules/all-agents.md' 2>/dev/null)" ]; then
            fail "Vault/Rules/all-agents.md is not tracked — root CLAUDE.md imports nothing"
            check21_pass=false
        fi
        continue
    fi
    if [ "$(tr -d '\r' < "$PROJECT_ROOT/$stub_rel")" != "@AGENTS.md" ]; then
        fail "$stub_rel is not a one-line '@AGENTS.md' stub — move its content into $stub_dir/AGENTS.md"
        check21_pass=false
    fi
    if [ ! -f "$PROJECT_ROOT/$stub_dir/AGENTS.md" ]; then
        fail "$stub_rel has no sibling AGENTS.md — the @AGENTS.md import resolves to nothing"
        check21_pass=false
    fi
done < <(git -C "$PROJECT_ROOT" ls-files -z -- 'CLAUDE.md' '*/CLAUDE.md' 2>/dev/null)

# Reverse leg: every tracked AGENTS.md needs a tracked sibling CLAUDE.md stub,
# or Claude Code (which prefers CLAUDE.md) may never load it. The stub's
# content is already checked by the forward leg above.
while IFS= read -r -d '' agents_rel; do
    agents_dir=$(dirname "$agents_rel")
    sibling_rel="CLAUDE.md"
    [ "$agents_dir" != "." ] && sibling_rel="$agents_dir/CLAUDE.md"
    if [[ "$check21_stubs" != *$'\n'"$sibling_rel"$'\n'* ]]; then
        fail "$agents_rel has no tracked sibling CLAUDE.md '@AGENTS.md' stub — expected $sibling_rel"
        check21_pass=false
    fi
done < <(git -C "$PROJECT_ROOT" ls-files -z -- 'AGENTS.md' '*/AGENTS.md' 2>/dev/null)

# Loud-fail: the root stub is always tracked, so zero means git or the
# pathspec broke — same guard shape as Check 18.
if [ "$check21_file_count" -eq 0 ]; then
    fail "No tracked CLAUDE.md stubs found — git ls-files failed or pathspec broken"
    check21_pass=false
fi

$check21_pass && pass "All $check21_file_count tracked CLAUDE.md stubs import their target (root: Vault/Rules/all-agents.md; folder-tier: sibling AGENTS.md), and every tracked AGENTS.md has one"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 22 — git hooks are executable (WARN)
#
# Google Drive for desktop drops POSIX mode bits on any file it downloads from
# another device, so a hook can land as -rw------- and git skips it with "hook
# was ignored" — pre-commit's guard is then silently off. The session hook and
# update.sh restore the bit; this check surfaces a clone where neither has run.
# Skipped (plain note, never a warning) on Windows, which has no exec bit, and
# when core.hooksPath is not .githooks, because git is not reading these hooks.
# git -C, because this validator never cds into PROJECT_ROOT.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 22: git hooks are executable ---"
check22_pass=true
check22_hooks_path=$(git -C "$PROJECT_ROOT" config --get core.hooksPath 2>/dev/null)
case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*)
        echo "  Check 22 skipped — Windows has no exec bit"
        check22_pass=false
        ;;
    *)
        if [ "$check22_hooks_path" != ".githooks" ]; then
            echo "  Check 22 skipped — core.hooksPath is ${check22_hooks_path:-unset}, not .githooks"
            check22_pass=false
        else
            for hook in pre-commit pre-push; do
                if [ ! -f "$PROJECT_ROOT/.githooks/$hook" ]; then
                    echo "  Check 22 note — .githooks/$hook is missing, nothing to test"
                    check22_pass=false
                elif [ ! -x "$PROJECT_ROOT/.githooks/$hook" ]; then
                    warn ".githooks/$hook is not executable, so git skips it — fix: chmod +x .githooks/pre-commit .githooks/pre-push"
                    check22_pass=false
                fi
            done
        fi
        ;;
esac
$check22_pass && pass "Both git hooks in .githooks/ are executable"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 23 — settings.json marketplace keys match their registered names (WARN)
#
# Motivating incident: #154 added the claude-mem marketplace to
# .claude/settings.json under the key `claude-mem`, but Claude Code registers a
# marketplace under its manifest `name` — `thedotmack` — so every
# `claude-mem@claude-mem` plugin ID failed to resolve. Nothing caught it; a user
# hit the "not found" prompt, and #332 renamed the key and plugin ID by hand.
#
# Source of truth is Claude Code's own registry, known_marketplaces.json, matched
# by source repo — not marketplaces/<settings-key>/.claude-plugin/marketplace.json.
# Claude Code installs each marketplace under its registered name, so a
# mis-keyed entry has no directory at its settings key: the per-key lookup
# would have read #154 as "not installed" and passed. installLocation is never
# read (backslashed on Windows).
#
# WARN, not FAIL: the registry is machine-local state outside the repo. CI and
# fresh clones have none, so a FAIL would make the same tree pass in CI and
# fail locally. Absent registry = pass-skip (as Check 15); keys whose repo is
# not registered on this machine get a plain note (as Check 22), not a warning.
#
# Base dir: CLAUDE_CONFIG_DIR, else the user home Claude Code itself resolves.
# On Windows that is USERPROFILE (Node's os.homedir()), not a custom Git Bash
# HOME — reading HOME there would silently skip the check.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 23: Marketplace keys match their registered names ---"
case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*) check23_home="${USERPROFILE:-$HOME}" ;;
    *)                    check23_home="${HOME:-$USERPROFILE}" ;;
esac
check23_registry="${CLAUDE_CONFIG_DIR:-$check23_home/.claude}/plugins/known_marketplaces.json"

if [ ! -f "$check23_registry" ]; then
    pass "Check 23 skipped — no known_marketplaces.json (normal on CI and fresh clones)"
elif ! command -v jq >/dev/null 2>&1 || [ ! -f "$SETTINGS_FILE" ]; then
    warn "Check 23 skipped — jq or settings.json unavailable"
elif ! jq -e 'type == "object"' "$check23_registry" >/dev/null 2>&1; then
    warn "Check 23 skipped — $check23_registry is not a valid JSON object"
else
    check23_pass=true
    check23_checked=0
    check23_unregistered=""
    check23_keys=$(jq -r '.extraKnownMarketplaces // {} | keys[]' "$SETTINGS_FILE" | tr -d '\r')
    [ -z "$check23_keys" ] && echo "  Check 23 note — settings.json registers no marketplaces, nothing to check"

    while IFS= read -r key; do
        [ -n "$key" ] || continue
        repo=$(jq -r --arg k "$key" '.extraKnownMarketplaces[$k].source | .repo // .url // empty' "$SETTINGS_FILE" | tr -d '\r')
        registered=""
        [ -n "$repo" ] && registered=$(jq -r --arg r "$repo" 'to_entries[] | select((.value.source.repo // .value.source.url // empty) == $r) | .key' "$check23_registry" | tr -d '\r')
        if [ -z "$registered" ]; then
            check23_unregistered="$check23_unregistered $key"
            continue
        fi
        check23_checked=$((check23_checked + 1))
        if ! grep -qxF -- "$key" <<< "$registered"; then
            check23_names=$(echo $registered | sed 's/ /` or `/g')
            warn "marketplace key \`$key\` in settings.json is registered as \`$check23_names\` — plugin IDs <plugin>@$key will not resolve; rename the settings key, and each <plugin>@$key ID in enabledPlugins, to \`$check23_names\`"
            check23_pass=false
        fi
    done <<< "$check23_keys"

    [ -n "$check23_unregistered" ] && echo "  Check 23 note — not registered on this machine, not checked:$check23_unregistered"
    $check23_pass && [ "$check23_checked" -gt 0 ] && pass "All $check23_checked registered marketplace key(s) in settings.json match their registered names"
fi
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 24 — Orchestrator rules hook: AGENTS.md size, hook tracked and registered
#
# Plan 228: root CLAUDE.md imports only Vault/Rules/all-agents.md, so the
# Orchestrator's rules (root AGENTS.md) reach the main session solely through
# .claude/hooks/load-orchestrator-rules.sh on SessionStart. Three legs, all FAIL:
#   (a) AGENTS.md is 9,000 characters or fewer — counted as characters, not
#       bytes (Claude Code counts characters). The hook itself refuses anything
#       over 10,000 bytes, so this leaves headroom for the header line and for
#       multi-byte characters. No python3 → falls back to bytes (bytes ≥
#       characters, so the fallback can only over-report, never miss).
#   (b) the hook file exists and is tracked (an untracked hook never ships);
#   (c) settings.json registers it under hooks.SessionStart (jq; grep fallback).
# Syntax is Check 18's job (bash -n), so no executable check here.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 24: Orchestrator rules hook (AGENTS.md size, hook tracked and registered) ---"
check24_pass=true
CHECK24_AGENTS="$PROJECT_ROOT/AGENTS.md"
CHECK24_HOOK_REL=".claude/hooks/load-orchestrator-rules.sh"
CHECK24_MAX_CHARS=9000

if [ ! -f "$CHECK24_AGENTS" ]; then
    fail "AGENTS.md missing — the Orchestrator rules hook has nothing to load"
    check24_pass=false
else
    if command -v python3 >/dev/null 2>&1; then
        check24_chars=$(python3 -c 'import sys; print(len(open(sys.argv[1], encoding="utf-8", newline="").read()))' "$CHECK24_AGENTS" 2>/dev/null)
        check24_unit="characters"
    fi
    if [ -z "${check24_chars:-}" ]; then
        check24_chars=$(wc -c < "$CHECK24_AGENTS" | tr -d ' ')
        check24_unit="bytes (python3 unavailable)"
    fi
    if [ "$check24_chars" -gt "$CHECK24_MAX_CHARS" ]; then
        fail "AGENTS.md is $check24_chars $check24_unit, over the $CHECK24_MAX_CHARS limit — move shared rules to Vault/Rules/all-agents.md"
        check24_pass=false
    fi
fi

if [ ! -f "$PROJECT_ROOT/$CHECK24_HOOK_REL" ]; then
    fail "$CHECK24_HOOK_REL missing — the main session never receives AGENTS.md"
    check24_pass=false
elif [ -z "$(git -C "$PROJECT_ROOT" ls-files -- "$CHECK24_HOOK_REL" 2>/dev/null)" ]; then
    fail "$CHECK24_HOOK_REL is not tracked — it will not ship"
    check24_pass=false
fi

if [ ! -f "$SETTINGS_FILE" ]; then
    fail "settings.json missing — cannot confirm $CHECK24_HOOK_REL is registered"
    check24_pass=false
elif command -v jq >/dev/null 2>&1; then
    if [ -z "$(jq -r '.hooks.SessionStart[]?.hooks[]?.command // empty' "$SETTINGS_FILE" 2>/dev/null | grep -F 'load-orchestrator-rules.sh')" ]; then
        fail "settings.json does not register $CHECK24_HOOK_REL under hooks.SessionStart"
        check24_pass=false
    fi
elif ! awk '/"SessionStart"/{p=1} p && /load-orchestrator-rules\.sh/{f=1} END{exit !f}' "$SETTINGS_FILE"; then
    fail "settings.json does not register $CHECK24_HOOK_REL under SessionStart (grep fallback; jq unavailable)"
    check24_pass=false
fi

$check24_pass && pass "AGENTS.md is $check24_chars $check24_unit (limit $CHECK24_MAX_CHARS); $CHECK24_HOOK_REL is tracked and registered under SessionStart"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Check 25 — 200k soft-limit hooks: present, tracked, registered; window set
#
# Plan 230: the soft limit is three hooks plus the auto-compact window. All FAIL:
#   (a) each hook file exists and is tracked (an untracked hook never ships);
#   (b) settings.json registers each under every event (and matcher) it needs:
#       PreCompact `auto` → precompact (a matcher-less entry would also block
#       `manual`); UserPromptSubmit and PostToolUse `*` → inject; PostCompact,
#       SessionStart `compact` and SessionEnd → clear (SessionStart without the
#       `compact` matcher would clear on `resume`);
#   (c) env CLAUDE_CODE_AUTO_COMPACT_WINDOW is a positive integer.
# Needs jq for (b) and (c); without it a loose grep confirms each hook name
# appears in settings.json. Syntax is Check 18's job.
# ──────────────────────────────────────────────────────────────────────────────
echo "--- Check 25: 200k soft-limit hooks (tracked, registered) and auto-compact window ---"
check25_pass=true
CHECK25_REGS="PreCompact|auto|soft-limit-precompact.sh
UserPromptSubmit||soft-limit-inject.sh
PostToolUse|*|soft-limit-inject.sh
PostCompact||soft-limit-clear.sh
SessionStart|compact|soft-limit-clear.sh
SessionEnd||soft-limit-clear.sh"

for check25_hook in soft-limit-precompact.sh soft-limit-inject.sh soft-limit-clear.sh; do
    check25_rel=".claude/hooks/$check25_hook"
    if [ ! -f "$PROJECT_ROOT/$check25_rel" ]; then
        fail "$check25_rel missing — the 200k soft limit is not enforced"
        check25_pass=false
    elif [ -z "$(git -C "$PROJECT_ROOT" ls-files -- "$check25_rel" 2>/dev/null)" ]; then
        fail "$check25_rel is not tracked — it will not ship"
        check25_pass=false
    fi
done

if [ ! -f "$SETTINGS_FILE" ]; then
    fail "settings.json missing — cannot confirm the soft-limit hooks are registered"
    check25_pass=false
elif command -v jq >/dev/null 2>&1; then
    while IFS='|' read -r check25_event check25_matcher check25_hook; do
        # Matcher-less events: the entry must have no matcher (or "" / "*"); others must match exactly.
        if [ -z "$(jq -r --arg e "$check25_event" --arg m "$check25_matcher" '
              .hooks[$e][]? | select(if $m == "" then ((.matcher // "") | (. == "" or . == "*")) else .matcher == $m end)
              | .hooks[]?.command // empty' "$SETTINGS_FILE" 2>/dev/null | grep -F "$check25_hook")" ]; then
            fail "settings.json does not register $check25_hook under hooks.$check25_event${check25_matcher:+ (matcher \"$check25_matcher\")}"
            check25_pass=false
        fi
    done <<EOF
$CHECK25_REGS
EOF
    check25_window=$(jq -r '.env.CLAUDE_CODE_AUTO_COMPACT_WINDOW // empty' "$SETTINGS_FILE" 2>/dev/null)
    case "$check25_window" in
        ''|*[!0-9]*|0) fail "settings.json env CLAUDE_CODE_AUTO_COMPACT_WINDOW is unset or not a positive integer (got '${check25_window}')"; check25_pass=false ;;
    esac
else
    for check25_hook in soft-limit-precompact.sh soft-limit-inject.sh soft-limit-clear.sh CLAUDE_CODE_AUTO_COMPACT_WINDOW; do
        if ! grep -qF "$check25_hook" "$SETTINGS_FILE"; then
            fail "settings.json does not mention $check25_hook (grep fallback; jq unavailable)"
            check25_pass=false
        fi
    done
fi

$check25_pass && pass "soft-limit hooks tracked and registered; CLAUDE_CODE_AUTO_COMPACT_WINDOW=${check25_window:-set}"
echo ""

# ──────────────────────────────────────────────────────────────────────────────
# Summary
# ──────────────────────────────────────────────────────────────────────────────
echo "==================================="
if [ "$fail_count" -gt 0 ] && [ "$warn_count" -gt 0 ]; then
    echo -e "${RED}RESULT: FAIL${NC} ($fail_count failure(s), ${YELLOW}$warn_count warning(s)${NC})"
elif [ "$fail_count" -gt 0 ]; then
    echo -e "${RED}RESULT: FAIL${NC} ($fail_count failure(s))"
elif [ "$warn_count" -gt 0 ]; then
    echo -e "${GREEN}RESULT: PASS${NC} (${YELLOW}$warn_count warning(s)${NC})"
else
    echo -e "${GREEN}RESULT: PASS${NC} (clean)"
fi
echo "==================================="
echo ""

if [ "$fail_count" -gt 0 ]; then
    exit 1
else
    exit 0
fi
