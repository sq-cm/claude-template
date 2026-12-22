#!/usr/bin/env bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

MAP_FILE="$PROJECT_ROOT/Vault/Memory/theme-name-map.md"
AGENTS_DIR="$PROJECT_ROOT/.claude/agents"
EXCEPTIONS_FILE="$PROJECT_ROOT/Vault/Memory/tool-exceptions.md"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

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

# Windows jq ends each output line with CRLF. This strips that one CR, keeps any
# CR inside a value, and returns jq's exit status.
jq_lines() ( set -o pipefail; jq -r "$@" | LC_ALL=C sed $'s/\r$//' )

echo ""
echo "=== Template Vault Validator ==="
echo "    Project root: $PROJECT_ROOT"
echo ""

if [ ! -f "$MAP_FILE" ]; then
    echo -e "${RED}FATAL: theme-name-map.md not found at $MAP_FILE — cannot run checks 1-4.${NC}"
    echo -e "${RED}       Run Check 8 result will also FAIL for this missing seed file.${NC}"
    fail_count=1
    echo ""
    echo "Summary: FAIL ($fail_count fail, $warn_count warn) — fatal prerequisite missing"
    exit 1
fi

source "$SCRIPT_DIR/lib/map-parse.sh"

yaml_lines=$(load_yaml_lines "$MAP_FILE")

echo "--- Check 1: Path-table files exist in .claude/agents/ ---"
check1_pass=true
while IFS= read -r fname; do
    if [ -f "$AGENTS_DIR/$fname" ]; then
        :
    else
        fail "Path-table entry '$fname' not found at $AGENTS_DIR/$fname"
        check1_pass=false
    fi
done < <(get_path_table_files)

$check1_pass && pass "All path-table files exist in .claude/agents/"
echo ""

echo "--- Check 2: No orphan agent files ---"
check2_pass=true
path_table_files=$(get_path_table_files)
for fpath in "$AGENTS_DIR"/*.md; do
    fname=$(basename "$fpath")
    [[ "$fname" == "CLAUDE.md" || "$fname" == "AGENTS.md" ]] && continue
    if echo "$path_table_files" | grep -qxF "$fname"; then
        :
    else
        fail "Agent file '$fname' is not listed in the path table (orphan)"
        check2_pass=false
    fi
done

$check2_pass && pass "All agent files appear in the path table"
echo ""

echo "--- Check 3: YAML tokens and path-table rows match 1:1 ---"
check3_pass=true
yaml_tokens=$(get_yaml_tokens)
path_table_tokens=$(get_path_table_tokens)

while IFS= read -r tok; do
    if ! echo "$path_table_tokens" | grep -qxF "$tok"; then
        fail "YAML token '$tok' has no corresponding path-table row"
        check3_pass=false
    fi
done < <(echo "$yaml_tokens")

while IFS= read -r tok; do
    if ! echo "$yaml_tokens" | grep -qxF "$tok"; then
        fail "Path-table token '$tok' has no corresponding YAML entry"
        check3_pass=false
    fi
done < <(echo "$path_table_tokens")

$check3_pass && pass "YAML tokens and path-table rows match 1:1"
echo ""

echo "--- Check 4: @{Token} references resolve to known YAML tokens ---"
check4_pass=true

all_known_tokens=$(echo "$yaml_lines" | while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue
    line="${line%%#*}"
    token=$(trim "${line%%:*}")
    echo "$token"
done)

governance_tokens=$(
    {
        grep -rEho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/.claude/" 2>/dev/null
        grep -rEho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/Resources/" \
            --exclude-dir=Demos --exclude-dir=Research 2>/dev/null
        grep -Eho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/AGENTS.md" \
            "$PROJECT_ROOT/Vault/Rules/all-agents.md" \
            "$PROJECT_ROOT/Vault/Memory/AGENTS.md" 2>/dev/null
        grep -Eho '@\{[A-Za-z]+\}' "$PROJECT_ROOT/README.md" 2>/dev/null
    } | sed 's/@{//;s/}//' | sort -u
)

while IFS= read -r tok; do
    [[ -z "$tok" ]] && continue
    [[ "$tok" == "RoleToken" ]] && continue
    if ! echo "$all_known_tokens" | grep -qxF "$tok"; then
        fail "Unmapped @{$tok} in governance files"
        check4_pass=false
    fi
done < <(echo "$governance_tokens")

$check4_pass && pass "All @{Token} references in governance files are mapped"

warn_sources=()
[ -d "$PROJECT_ROOT/Workspace/Projects" ] && warn_sources+=("$PROJECT_ROOT/Workspace/Projects")
[ -d "$PROJECT_ROOT/Vault/Memory/Notes" ] && warn_sources+=("$PROJECT_ROOT/Vault/Memory/Notes")
[ -d "$PROJECT_ROOT/Resources/Research" ] && warn_sources+=("$PROJECT_ROOT/Resources/Research")

KNOWN_BENIGN_TOKENS=$'AnalyticsReportingSpecialist\nBrandStrategist\nCinemaShowrunner\nCompetitiveIntelligenceSpecialist\nContentStrategist\nCopyWriter\nCopywriter\nCreativeDirector\nCreativeTechnologist\nHRLead\nLegalComplianceWriter\nMarketResearchSpecialist\nMobileDeveloper\nn\nPaidMediaSpecialist\nProjectManager\nSeedanceDirector\nSeniorResearcher\nSEOSpecialist\nStillsDirector\nToken\nUXDesigner\nUXUIDesigner\nVideoMotionProducer\nVisualAIProducer'

if [ ${#warn_sources[@]} -gt 0 ]; then
    warn_tokens=$(
        for src in "${warn_sources[@]}"; do
            grep -rEho '@\{[A-Za-z]+\}' "$src" 2>/dev/null
        done | sed 's/@{//;s/}//' | sort -u
    )
    while IFS= read -r tok; do
        [[ -z "$tok" ]] && continue
        [[ "$tok" == "RoleToken" ]] && continue
        echo "$KNOWN_BENIGN_TOKENS" | grep -qxF "$tok" && continue
        if ! echo "$all_known_tokens" | grep -qxF "$tok"; then
            warn "Unmapped @{$tok} in Workspace/Projects, Vault/Memory/Notes or Resources/Research (non-fatal)"
        fi
    done < <(echo "$warn_tokens")
fi
echo ""

echo "--- Check 5: Persona frontmatter tools validation ---"
check5_pass=true
BASELINE="Read Write Edit Glob Grep Bash"
active_rows=$(awk '/^## Active exceptions/{a=1;next} /^## /{a=0} a && /^\|/' "$EXCEPTIONS_FILE" 2>/dev/null)

for fpath in "$AGENTS_DIR"/*.md; do
    fname=$(basename "$fpath")
    [[ "$fname" == "CLAUDE.md" || "$fname" == "AGENTS.md" ]] && continue

    frontmatter=$(awk '
        { sub(/\r$/, "") }
        /^---$/ { count++; if (count == 2) exit; next }
        count == 1 { print }
    ' "$fpath")

    tools_section=$(echo "$frontmatter" | awk '
        { sub(/\r$/, "") }
        /^tools:/ { in_tools=1; line=$0; sub(/^tools:[ \t]*/, "", line); gsub(/[\[\]]/, "", line); gsub(/,/, "\n", line); if (line != "") print line; next }
        in_tools && /^  - / { sub(/^  - /, ""); print; next }
        in_tools && /^[a-zA-Z]/ { exit }
        in_tools && /^\[/ { gsub(/[\[\]]/, ""); gsub(/,/, "\n"); print; exit }
    ')

    # POSIX [[:space:]] — NOT [ \t], which on BSD/macOS sed is the literal
    # character class {space, backslash, t} and strips a trailing 't'
    # (e.g. "Edit" -> "Edi").
    tool_list=$(echo "$tools_section" | tr ',' '\n' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | grep -v '^$')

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

        if echo "$tool" | grep -qE '^["'\'']?(Agent|Task)([^A-Za-z0-9_]|$)'; then
            fail "$fname: '$tool' found in frontmatter tools: (depth-1 invariant: no Agent/Task in any form)"
            check5_pass=false
            continue
        fi

        # Web-access tools are never grantable, whatever the registry says
        # (Persona Template SOP, Non-canonical tool exceptions). For an mcp__
        # name the tool is the part after the last "__".
        web_name="${tool#[\"\']}"
        case "$web_name" in mcp__*) web_name="${web_name##*__}" ;; esac
        if echo "$web_name" | grep -qE '^(WebFetch([^A-Za-z0-9_]|$)|ctx_|browser_)'; then
            fail "$fname: '$tool' in frontmatter tools: is never grantable (web-access tools WebFetch, ctx_*, browser_* are Orchestrator-mediated; no Active row can sanction them)"
            check5_pass=false
            continue
        fi

        if ! echo "$BASELINE" | grep -qw "$tool"; then
            if echo "$active_rows" | awk -F'|' -v s="\`${fname%.md}\`" -v t="\`$tool\`" 'index($2,s)&&index($3,t){f=1} END{exit !f}'; then
                :
            else
                fail "$fname: non-baseline tool '$tool' has no Active row in tool-exceptions.md naming stem '${fname%.md}' and the tool"
                check5_pass=false
            fi
        fi
    done < <(echo "$tool_list")
done

$check5_pass && pass "All persona frontmatter tools are within baseline (no Agent/Task, no web-access tools, no unregistered extras)"
echo ""

echo "--- Check 6: Internal markdown links resolve ---"
check6_pass=true

link_failures=0

check_links_file() {
    local source_file="$1"
    local source_rel="$2"
    local source_dir="${source_file%/*}"
    [ "$source_dir" = "$source_file" ] && source_dir="."

    # LC_ALL=C on each tool: in a UTF-8 locale a byte that is not valid UTF-8
    # makes awk, grep or sed drop the link or stop, and the file then passes
    # unchecked (seen on macOS 27).
    LC_ALL=C awk '
        { just_closed = 0 }
        in_comment {
            i = index($0, "-->")
            if (i == 0) next
            in_comment = 0
            just_closed = 1
            $0 = substr($0, i + 3)
        }
        # A fence may open after a list marker ("- ```"); it closes on a bare
        # fence line, so the two are matched separately. A fence may also sit
        # in a blockquote ("> ```"); it closes on a quoted fence line, or when
        # the blockquote ends (the first line without ">"), and that line is
        # then read as normal text.
        in_fence && fence_quoted && $0 !~ /^[[:space:]]*>/ { in_fence = 0; fence_quoted = 0 }
        in_fence && fence_quoted { if ($0 ~ /^[[:space:]]*(>[[:space:]]*)+(```|~~~)/) { in_fence = 0; fence_quoted = 0 }; next }
        in_fence { if ($0 ~ /^[[:space:]]*(```|~~~)/) in_fence = 0; next }
        /^[[:space:]]*(>[[:space:]]*)*(([-*+]|[0-9]+[.)])[[:space:]]+)?(```|~~~)/ { in_fence = 1; fence_quoted = ($0 ~ /^[[:space:]]*>/); next }
        !in_fence && !just_closed && /^[[:space:]]*<!--/ {
            rest = substr($0, index($0, "<!--") + 4)
            i = index(rest, "-->")
            if (i == 0) { in_comment = 1; next }
            $0 = substr(rest, i + 3)
        }
        !in_fence { print }
        END {
            if (in_comment) print "](<!--UNCLOSED-->)"
            if (in_fence && !fence_quoted) print "](<!--UNCLOSED-FENCE-->)"
        }
    ' "$source_file" 2>/dev/null | LC_ALL=C grep -Eo '\]\([^)]+\)' | LC_ALL=C sed 's/^](//' | LC_ALL=C sed 's/)$//' | while IFS= read -r raw_target; do
        case "$raw_target" in
            http://*|https://*|mailto:*) continue ;;
            \#*) continue ;;
            '<!--UNCLOSED-->')
                echo "Unclosed HTML comment in $source_rel: a line-start '<!--' has no closing '-->', so the rest of the file is unchecked"
                continue ;;
            '<!--UNCLOSED-FENCE-->')
                echo "Unclosed code fence in $source_rel: a fence opened with \`\`\` or ~~~ is never closed, so the rest of the file is unchecked"
                continue ;;
        esac

        target="${raw_target%%#*}"
        [ -z "$target" ] && continue
        target="${target//%20/ }"

        if [ "${target:0:1}" = "/" ]; then
            resolved="$PROJECT_ROOT$target"
        else
            resolved="$source_dir/$target"
        fi

        while [[ "$resolved" == *//* ]]; do
            resolved="${resolved//\/\///}"
        done

        if [ ! -e "$resolved" ]; then
            # A missing target passes only when git ignores it (a local-only
            # file) and its parent folder holds a tracked file, so the result
            # is the same on every clone.
            if git -C "$PROJECT_ROOT" check-ignore -q -- "$resolved" 2>/dev/null &&
                [ -n "$(git --literal-pathspecs -C "$PROJECT_ROOT" ls-files -- "$(dirname "$resolved")" 2>/dev/null | head -n 1)" ]; then
                continue
            fi
            echo "Broken link in $source_rel: '$raw_target'"
        fi
    done
}

check6_file_count=0
while IFS= read -r -d '' check6_rel; do
    check6_file_count=$((check6_file_count + 1))
    [ -f "$PROJECT_ROOT/$check6_rel" ] || continue
    # Opening the file is the real test; -r can say yes where a read fails.
    if ! { : < "$PROJECT_ROOT/$check6_rel"; } 2>/dev/null; then
        fail "Unreadable file $check6_rel: its links were not checked"
        check6_pass=false
        continue
    fi
    while IFS= read -r check6_msg; do
        fail "$check6_msg"
        check6_pass=false
    done < <(check_links_file "$PROJECT_ROOT/$check6_rel" "$check6_rel" < /dev/null)
done < <(git -C "$PROJECT_ROOT" ls-files -z --cached --others --exclude-standard -- '*.md' 2>/dev/null)

if [ "$check6_file_count" -eq 0 ]; then
    fail "git ls-files found no .md files — internal links not checked"
    check6_pass=false
fi

$check6_pass && pass "All internal markdown links resolve"
echo ""

echo "--- Check 7: Doc counts match README assertions ---"
check7_pass=true

TRIPWIRE_AGENT_COUNT=2
TRIPWIRE_SKILL_COUNT=53

live_agent_count=$(ls "$AGENTS_DIR"/*.md 2>/dev/null | grep -Ecv '/(CLAUDE|AGENTS)\.md$' | tr -d ' ')
live_skill_count=$(find "$PROJECT_ROOT/.claude/skills" -maxdepth 1 -mindepth 1 -type d 2>/dev/null | wc -l | tr -d ' ')

if [ "$live_agent_count" -ne "$TRIPWIRE_AGENT_COUNT" ]; then
    fail "Live agent count is $live_agent_count, TRIPWIRE_AGENT_COUNT is $TRIPWIRE_AGENT_COUNT — change the number on purpose when adding or removing an agent; never derive it live"
    check7_pass=false
fi

if [ "$live_skill_count" -ne "$TRIPWIRE_SKILL_COUNT" ]; then
    fail "Live skill count is $live_skill_count, TRIPWIRE_SKILL_COUNT is $TRIPWIRE_SKILL_COUNT — change the number on purpose when adding or removing a skill; never derive it live"
    check7_pass=false
fi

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

echo "--- Check 8: Required seed files present ---"
check8_pass=true

seed_files=(
    "$PROJECT_ROOT/Vault/Memory/context.example.md"
    "$PROJECT_ROOT/Resources/Onboarding/Notes.example.md"
    "$PROJECT_ROOT/Vault/Memory/MEMORY.md"
    "$PROJECT_ROOT/Vault/Memory/theme-name-map.md"
    "$PROJECT_ROOT/Workspace/Projects/Template/HISTORY.md"
    "$PROJECT_ROOT/Workspace/Projects/Template/CONTEXT.md"
    "$PROJECT_ROOT/Workspace/Projects/Template/README.md"
    "$PROJECT_ROOT/Workspace/Chats/README.md"
    "$PROJECT_ROOT/Workspace/Inbox/README.md"
)

for sf in "${seed_files[@]}"; do
    if [ -f "$sf" ]; then
        :
    else
        fail "Seed file missing: $sf"
        check8_pass=false
    fi
done

$check8_pass && pass "All required seed files present"
echo ""

echo "--- Check 9: Reference integrity (settings.json scripts + command files) ---"
check9_pass=true
SETTINGS_FILE="$PROJECT_ROOT/.claude/settings.json"

if [ ! -f "$SETTINGS_FILE" ]; then
    fail ".claude/settings.json not found — cannot verify hook/statusLine script paths"
    check9_pass=false
else
    settings_script_paths=$(grep -Eo '\.claude/[A-Za-z0-9_./-]+\.sh' "$SETTINGS_FILE" | sort -u)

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

for cmd_md in "$PROJECT_ROOT/.claude/commands/"*.md; do
    [ -f "$cmd_md" ] || continue
    cmd_name=$(basename "$cmd_md" .md)

    if [ "$(head -1 "$cmd_md" | tr -d '\r')" != "---" ]; then
        fail "/$cmd_name: no YAML frontmatter block — command file must open with a --- fence"
        check9_pass=false
        continue
    fi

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

echo "--- Check 10: Persona model pins match documented tiers ---"
check10_pass=true
ALLOWED_MODELS="claude-sonnet-5-6 claude-opus-5-6 claude-fable-5-2"
FABLE_PIN_COUNT=1
OPUS56_PIN_COUNT=1
ALLOWED_EFFORTS="low medium high xhigh max"
XHIGH_EFFORT_COUNT=1
HIGH_EFFORT_COUNT=1
MEDIUM_EFFORT_COUNT=0
xhigh_effort_live=0
high_effort_live=0
medium_effort_live=0
fable_pin_live=0
opus56_pin_live=0

for fpath in "$AGENTS_DIR"/*.md; do
    fname=$(basename "$fpath")
    [[ "$fname" == "CLAUDE.md" || "$fname" == "AGENTS.md" ]] && continue

    # The index blob, not the working file: model-choices.sh rewrites the
    # working copy per clone (skip-worktree), and pre-commit must see what is
    # staged. An untracked persona has no blob, so read the file itself.
    frontmatter=$( { git -C "$PROJECT_ROOT" show ":./.claude/agents/$fname" 2>/dev/null || cat "$fpath"; } | awk '
        { sub(/\r$/, "") }
        /^---$/ { count++; if (count == 2) exit; next }
        count == 1 { print }
    ')

    model_pin=$(echo "$frontmatter" | sed -n 's/^model:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]*$//')

    if [ -z "$model_pin" ]; then
        fail "$fname: no 'model:' pin in frontmatter — every persona must pin a documented tier"
        check10_pass=false
        continue
    fi

    case " $ALLOWED_MODELS " in
        *" $model_pin "*) : ;;
        *)
            fail "$fname: model pin '$model_pin' not in documented tiers ($ALLOWED_MODELS) — typo or undocumented model"
            check10_pass=false
            ;;
    esac

    [ "$model_pin" = "claude-fable-5-2" ] && ((fable_pin_live++))
    [ "$model_pin" = "claude-opus-5-6" ] && ((opus56_pin_live++))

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

if [ "$opus56_pin_live" -ne "$OPUS56_PIN_COUNT" ]; then
    warn "claude-opus-5-6 pin count is $opus56_pin_live, tripwire expects $OPUS56_PIN_COUNT — update OPUS56_PIN_COUNT in this script on any Opus 5.6 promotion/revert (that is its job)"
fi

if [ "$xhigh_effort_live" -ne "$XHIGH_EFFORT_COUNT" ]; then
    warn "effort: xhigh count is $xhigh_effort_live, tripwire expects $XHIGH_EFFORT_COUNT — update XHIGH_EFFORT_COUNT in this script on any Gatekeeper (Quinn or Odin) change (that is its job)"
fi

if [ "$high_effort_live" -ne "$HIGH_EFFORT_COUNT" ]; then
    warn "effort: high count is $high_effort_live, tripwire expects $HIGH_EFFORT_COUNT — update HIGH_EFFORT_COUNT in this script on any Judgement-tier or Gatekeeper effort change (that is its job)"
fi

if [ "$medium_effort_live" -ne "$MEDIUM_EFFORT_COUNT" ]; then
    warn "effort: medium count is $medium_effort_live, tripwire expects $MEDIUM_EFFORT_COUNT — update MEDIUM_EFFORT_COUNT in this script on any Production-tier change, new default-tier persona or Quinn effort change (that is its job)"
fi

$check10_pass && pass "All persona model pins and effort values match documented tiers"
echo ""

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

    body=$(awk '
        { sub(/\r$/, "") }
        fences >= 2 { print; next }
        /^---$/ { fences++ }
    ' "$skill_md")

    body_len=${#body}
    if [ "$body_len" -lt "$BODY_MIN" ]; then
        warn "$sname: body $body_len chars — looks like a stub (< $BODY_MIN)"
    fi

    if echo "$description" | grep -qF "Explicit invocation tool" && ! echo "$frontmatter" | grep -qE '^disable-model-invocation:[[:space:]]*true'; then
        fail "$sname: description declares explicit-invocation-only but frontmatter lacks disable-model-invocation: true"
        check11_pass=false
    fi
done

$check11_pass && pass "All $live_skill_count skills have SKILL.md, name/description frontmatter, descriptions within the 1024-char cap"
echo ""

# CHANGELOG_EXEMPT_PRS is a maintained tripwire constant (same pattern as
# Check 7's TRIPWIRE_* and Check 10's FABLE_PIN_COUNT) pointing at CHANGELOG.md:3's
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
#                 second commit on #256's own branch. A squash-merge landing
#                 between approval and the entry commit can produce this with
#                 nobody ignoring anything — a race, not negligence. #257 is
#                 exempted here so it doesn't masquerade as a genuine miss, not
#                 because the pattern is routine; a repeat is a cue to check for
#                 that race, not to widen this class.
#   269         — changelog backfill for #262; pure-backfill class (#82/#100/#205).
#   290         — changelog backfill for #289; pure-backfill class (#82/#100/#205).
#   310         — changelog backfill for #307; pure-backfill class (#82/#100/#205).
#   331         — changelog backfill for #329; pure-backfill class (#82/#100/#205).
#   379         — changelog backfill for #378; pure-backfill class (#82/#100/#205).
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
        if ! LC_ALL=C grep -qE "^- .*\(#$n\)\.?[[:space:]]*$" "$PROJECT_ROOT/CHANGELOG.md"; then
            warn "PR #$n in recent history has no CHANGELOG entry (backfill it, or add to CHANGELOG_EXEMPT_PRS if it fits one of the exempt classes documented above)"
            check12_pass=false
        fi
    done

    $check12_pass && pass "All merged PRs in the last 30 commits are reconciled against CHANGELOG.md"
fi

changelog_bytes=$(wc -c < "$PROJECT_ROOT/CHANGELOG.md" | tr -d ' ')
if [ "$changelog_bytes" -gt 200000 ]; then
    warn "CHANGELOG.md is $changelog_bytes bytes (over 200000) — move the oldest months to the top of Vault/Logs/CHANGELOG-Archive.md"
fi
echo ""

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

echo "--- Check 14: REQUIRED_KEYS plugin flags are all satisfiable ---"
check14_pass=true
HOOK_FILE="$PROJECT_ROOT/.claude/hooks/session-start-onboarding.sh"

if ! command -v jq >/dev/null 2>&1 || [ ! -f "$HOOK_FILE" ] || [ ! -f "$SETTINGS_FILE" ]; then
    warn "Check 14 skipped — jq, hook script, or settings.json unavailable"
else
    required_keys=$(grep -m1 '^REQUIRED_KEYS=' "$HOOK_FILE" | sed -E 's/^REQUIRED_KEYS="(.*)"$/\1/')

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
                    enabled=$(jq_lines --arg n "$name" '.enabledPlugins | to_entries[] | select(.key | startswith($n + "@")) | .value' "$SETTINGS_FILE")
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

echo "--- Check 15: context.md injected-size budget ---"
CONTEXT_FILE="$PROJECT_ROOT/Vault/Memory/context.md"
CONTEXT_BUDGET_BYTES=3072

if [ ! -f "$CONTEXT_FILE" ]; then
    pass "Check 15 skipped — no local context.md (normal on a fresh clone)"
elif ! command -v perl >/dev/null 2>&1; then
    warn "Check 15 skipped — perl unavailable, injected size not measured"
else
    injected_bytes=$(bash "$SCRIPT_DIR/lib/context-size.sh" "$CONTEXT_FILE")
    if [ -z "$injected_bytes" ]; then
        warn "Check 15 skipped — lib/context-size.sh could not read context.md"
    elif [ "$injected_bytes" -gt "$CONTEXT_BUDGET_BYTES" ]; then
        warn "context.md injects $injected_bytes bytes comment-stripped, budget is $CONTEXT_BUDGET_BYTES — run /memory-reconcile (step 9 demotes the oldest Project-context pointers)"
    else
        pass "context.md injected size $injected_bytes bytes is within the $CONTEXT_BUDGET_BYTES-byte budget"
    fi
fi
echo ""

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

echo "--- Check 17: Learn-page catalog exact-set parity (LEARN_OMITTED) ---"
LEARN_FILE="$PROJECT_ROOT/Resources/Learn/index.html"
COMMANDS_DIR="$PROJECT_ROOT/.claude/commands"

LEARN_OMITTED="skill:advisor-checkpoint
skill:brainstorming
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
    learn_entries=$(sed -n '/^const SLASH_COMMANDS = \[/,/^\];/p' "$LEARN_FILE" \
        | grep -v 'plugin: true' \
        | grep -oE '\{ name: "/?[^"]*", type: "[^"]*"' \
        | sed -E 's|\{ name: "/?([^"]*)", type: "([^"]*)"|\2:\1|')

    disk_entries=""
    for sdir in "$SKILLS_DIR"/*/; do
        [ -d "$sdir" ] || continue
        sname=$(basename "$sdir")
        [ -f "$sdir/SKILL.md" ] || continue
        disk_entries="${disk_entries}skill:$sname"$'\n'
    done
    for fpath in "$COMMANDS_DIR"/*.md; do
        [ -e "$fpath" ] || continue
        cname=$(basename "$fpath" .md)
        disk_entries="${disk_entries}command:$cname"$'\n'
    done
    for fpath in "$STYLES_DIR"/*.md; do
        [ -e "$fpath" ] || continue
        frontmatter=$(awk '
            { sub(/\r$/, "") }
            /^---$/ { count++; if (count == 2) exit; next }
            count == 1 { print }
        ' "$fpath")
        style_name=$(echo "$frontmatter" | sed -n 's/^name:[[:space:]]*//p' | head -1 | sed 's/[[:space:]]*$//')
        [ -n "$style_name" ] || continue
        disk_entries="${disk_entries}style:$style_name"$'\n'
    done

    check17_pass=true

    while IFS= read -r entry; do
        [ -n "$entry" ] || continue
        echo "$learn_entries" | grep -qxF "$entry" && continue
        echo "$LEARN_OMITTED" | grep -qxF "$entry" && continue
        warn "$entry exists on disk but is neither on the Learn page nor in LEARN_OMITTED (adding to LEARN_OMITTED needs a reason; never do it just to silence this warning)"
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

if [ "$check18_file_count" -eq 0 ]; then
    fail "No shell entry points found to syntax-check — glob set broken or scripts removed"
    check18_pass=false
fi

$check18_pass && pass "All $check18_file_count shell entry points parse cleanly with bash -n"
echo ""

echo "--- Check 19: Learn cheat-sheet Markdown/HTML twin parity ---"
CS_MD="$PROJECT_ROOT/Resources/Learn/prompt-formula-cheat-sheet.md"
CS_HTML="$PROJECT_ROOT/Resources/Learn/prompt-formula-cheat-sheet.html"
if [ ! -f "$CS_MD" ] || [ ! -f "$CS_HTML" ]; then
    warn "Check 19 skipped — twin file missing (${CS_MD#$PROJECT_ROOT/} / ${CS_HTML#$PROJECT_ROOT/}; tracked files, investigate)"
else
    check19_pass=true
    cs_md_norm()   { sed 's/`//g'; }
    cs_html_norm() { sed -e 's/<\/\{0,1\}code>//g' -e 's/&amp;/\&/g'; }

    cs_md_slots=$(sed -n 's/^| [0-9] | \*\*\(.*\)\*\* |.*/\1/p' "$CS_MD" | cs_md_norm)
    cs_html_slots=$(sed -n 's/^ *<td><strong>\(.*\)<\/strong><\/td>$/\1/p' "$CS_HTML" | cs_html_norm)
    cs_md_examples=$(sed -n 's/^### \(.*\)$/\1/p' "$CS_MD")
    cs_html_examples=$(sed -n 's/.*cs-example-card__header">\(.*\)<\/div>.*/\1/p' "$CS_HTML")
    cs_md_leadins=$(sed -n 's/^- \*\*\(.*\)\*\* .*/\1/p' "$CS_MD" | cs_md_norm)
    cs_html_leadins=$(sed -n 's/^ *<li><span><strong>\(.*\)<\/strong> .*/\1/p' "$CS_HTML" | cs_html_norm)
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

    cs_md_tpl=$(awk '/^## Fill-in-the-Blank Template/{p=1;next} /^---/{if(p)exit} p&&/^> /' "$CS_MD" | grep -c .)
    cs_html_tpl=$(sed -n '/<div class="cs-template-callout">/,/<button/p' "$CS_HTML" | grep -c '^ *<p>')
    cs_js_tpl=$(sed -n '/var TEMPLATE_TEXT=\[/,/^ *\]/p' "$CS_HTML" | grep -c "^ *'")
    if [ "$cs_md_tpl" -eq 0 ] || [ "$cs_md_tpl" != "$cs_html_tpl" ] || [ "$cs_md_tpl" != "$cs_js_tpl" ]; then
        warn "Learn cheat sheet template line counts disagree — Markdown $cs_md_tpl, HTML callout $cs_html_tpl, TEMPLATE_TEXT $cs_js_tpl"
        check19_pass=false
    fi

    cs_md_h2=$(grep -c '^## ' "$CS_MD")
    cs_html_h2=$(grep -c '<h2>' "$CS_HTML")
    if [ "$cs_md_h2" -eq 0 ] || [ "$cs_md_h2" != "$cs_html_h2" ]; then
        warn "Learn cheat sheet section counts disagree — Markdown ## $cs_md_h2, HTML <h2> $cs_html_h2"
        check19_pass=false
    fi

    $check19_pass && pass "Learn cheat sheet Markdown and HTML twin agree ($(printf '%s\n' "$cs_md_slots" | grep -c .) slots, $(printf '%s\n' "$cs_md_examples" | grep -c .) examples, $(printf '%s\n' "$cs_md_leadins" | grep -c .) lead-ins, $(printf '%s\n' "$cs_md_checks" | grep -c .) checklist items, $cs_md_tpl template lines, $cs_md_h2 sections)"
fi
echo ""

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
    ol_heading_count=$(grep -c '^## QA severity' "$OL_SOP")
    if [ "$ol_heading_count" -ne 1 ]; then
        warn "Output Locale SOP '## QA severity' heading count is $ol_heading_count (expected 1) — the two '§ QA severity' pointers break"
        check20_pass=false
    fi
    ol_section=$(awk '/^## QA severity/{p=1;next} /^## /{p=0} p' "$OL_SOP")
    ol_flag_rows=$(printf '%s\n' "$ol_section" | grep -c '^| Prose does not match the declared locale | \*\*FLAG\*\*')
    ol_block_rows=$(printf '%s\n' "$ol_section" | grep -c '^| Locale error inside a compliance-sensitive claim.*| \*\*BLOCK\*\* |')
    if [ "$ol_flag_rows" -ne 1 ] || [ "$ol_block_rows" -ne 1 ]; then
        warn "Output Locale SOP § QA severity table shape changed (FLAG rows $ol_flag_rows, BLOCK rows $ol_block_rows; expected 1/1) — re-read the three summaries"
        check20_pass=false
    fi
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

# Root CLAUDE.md is a one-line `@Vault/Rules/all-agents.md` import; each
# folder-tier CLAUDE.md is a one-line `@AGENTS.md` import, because Claude Code
# only auto-reads AGENTS.md when no CLAUDE.md (or CLAUDE.local.md) exists in the
# working directory or above (code.claude.com/docs/en/memory.md). Content
# drifting back into a stub would be read by Claude Code but missed by every
# AGENTS.md-reading check above (and by other agents).
echo "--- Check 21: CLAUDE.md files are @AGENTS.md stubs ---"
check21_pass=true
check21_file_count=0
check21_stubs=$'\n'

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

if [ "$check21_file_count" -eq 0 ]; then
    fail "No tracked CLAUDE.md stubs found — git ls-files failed or pathspec broken"
    check21_pass=false
fi

$check21_pass && pass "All $check21_file_count tracked CLAUDE.md stubs import their target (root: Vault/Rules/all-agents.md; folder-tier: sibling AGENTS.md), and every tracked AGENTS.md has one"
echo ""

# Google Drive for desktop drops POSIX mode bits on any file it downloads from
# another device (not in Google's docs; observed in this vault), so a hook can land as -rw------- and git skips it with "hook
# was ignored" — pre-commit's guard is then silently off. The session hook and
# update.sh restore the bit; this check surfaces a clone where neither has run.
# Skipped (plain note, never a warning) on Windows, which has no exec bit, and
# when core.hooksPath is not .githooks, because git is not reading these hooks.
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

# Source of truth is Claude Code's own registry, known_marketplaces.json, matched
# by source repo — not marketplaces/<settings-key>/.claude-plugin/marketplace.json.
# Claude Code installs each marketplace under its registered name, so a
# mis-keyed entry has no directory at its settings key: a per-key lookup
# would read it as "not installed" and pass. installLocation is never
# read (backslashed on Windows). The file and its fields are documented
# (code.claude.com/docs/en/plugins/loading.md); the keyed-by-name shape is observed.
# Plugins root: a non-empty CLAUDE_CODE_PLUGIN_CACHE_DIR (plugins/loading.md),
# else plugins/ under CLAUDE_CONFIG_DIR, else under the user home Claude Code
# itself resolves.
# On Windows that is USERPROFILE (Node's os.homedir()), not a custom Git Bash
# HOME — reading HOME there would silently skip the check.
echo "--- Check 23: Marketplace keys match their registered names ---"
case "$(uname -s 2>/dev/null)" in
    MINGW*|MSYS*|CYGWIN*) check23_home="${USERPROFILE:-$HOME}" ;;
    *)                    check23_home="${HOME:-$USERPROFILE}" ;;
esac
check23_root="${CLAUDE_CODE_PLUGIN_CACHE_DIR:-${CLAUDE_CONFIG_DIR:-$check23_home/.claude}/plugins}"
if command -v cygpath >/dev/null 2>&1; then
    check23_root=$(cygpath -u "$check23_root" 2>/dev/null || echo "$check23_root")
fi
check23_registry="$check23_root/known_marketplaces.json"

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

# AGENTS.md must be 9,000 characters or fewer — counted as characters, not
# bytes (Claude Code counts characters). The hook itself refuses anything over
# 10,000 bytes, so this leaves headroom for the header line and for multi-byte
# characters. No python3 → falls back to bytes (bytes ≥ characters, so the
# fallback can only over-report, never miss). Claude Code caps hook stdout at
# 10,000 characters and saves longer output to a file with a 2,000-character
# preview (code.claude.com/docs/en/hooks.md).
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

# Registration: PreCompact `auto` → precompact (a matcher-less entry would also block
#       `manual`); UserPromptSubmit and PostToolUse `*` → inject; PostCompact,
#       SessionStart `compact` and SessionEnd → clear (the `compact` matcher is
#       belt-and-braces: the clear script itself exits unless `source` is
#       `compact`, so it never clears on `resume` or `fork`);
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
        if [ -z "$(jq -r --arg e "$check25_event" --arg m "$check25_matcher" '
              .hooks[$e][]? | select(if $m == "" then ((.matcher // "") | (. == "" or . == "*")) else .matcher == $m end)
              | .hooks[]?.command // empty' "$SETTINGS_FILE" 2>/dev/null | grep -F "$check25_hook")" ]; then
            fail "settings.json does not register $check25_hook under hooks.$check25_event${check25_matcher:+ (matcher \"$check25_matcher\")}"
            check25_pass=false
        fi
    done <<EOF
$CHECK25_REGS
EOF
    check25_window=$(jq_lines '.env.CLAUDE_CODE_AUTO_COMPACT_WINDOW // empty' "$SETTINGS_FILE" 2>/dev/null)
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

# Runs every regression test, so a broken test shows as a FAIL whenever
# validate.sh runs. VALIDATE_RUNNING_TESTS stops a test that calls validate.sh
# from recursing.
echo "--- Check 26: Regression tests in Vault/Scripts/tests/ pass ---"
if [ -n "${VALIDATE_RUNNING_TESTS:-}" ]; then
    warn "Check 26 skipped — already running inside a regression test"
else
    export VALIDATE_RUNNING_TESTS=1
    check26_pass=true
    check26_count=0
    check26_warns=0
    # Output goes to a temp file, not $( ): command substitution waits on every
    # process holding the pipe, so an orphaned child would hang the validator.
    check26_out=$(mktemp "${TMPDIR:-/tmp}/validate-check26.XXXXXX") || check26_out=""
    [ -n "$check26_out" ] || { fail "could not create a temp file for regression test output"; check26_pass=false; }
    # On macOS, run tests under the stock /bin/bash 3.2, the oldest bash the
    # scripts must support; the shim makes a bare `bash` inside a test 3.2 too.
    check26_bash=bash
    check26_shim=""
    if [ "$(uname)" = "Darwin" ] && [ -x /bin/bash ]; then
        check26_bash=/bin/bash
        check26_shim=$(mktemp -d "${TMPDIR:-/tmp}/validate-check26-bash.XXXXXX") || check26_shim=""
        if [ -z "$check26_shim" ] || ! ln -s /bin/bash "$check26_shim/bash"; then
            fail "could not create the bash 3.2 shim for regression tests"
            check26_pass=false
            [ -n "$check26_out" ] && rm -f "$check26_out"
            check26_out=""
        fi
    fi
    # The test runs in its own process group, so Ctrl-C no longer reaches it.
    # Kill the group and remove the temp file before exiting.
    check26_pid=""
    trap '[ -n "$check26_pid" ] && kill -KILL -- "-$check26_pid" 2>/dev/null; [ -n "$check26_out" ] && rm -f "$check26_out"; [ -n "$check26_shim" ] && rm -rf "$check26_shim"; exit 130' INT TERM
    for check26_test in "$PROJECT_ROOT"/Vault/Scripts/tests/*.sh; do
        [ -n "$check26_out" ] || break
        if [ ! -f "$check26_test" ]; then
            fail "no regression tests found in Vault/Scripts/tests/"
            check26_pass=false
            break
        fi
        check26_count=$((check26_count + 1))
        check26_name=${check26_test#"$PROJECT_ROOT"/}
        # A syntax error also exits 2, which below means "could not run".
        # Catch it first so a broken test still FAILs.
        if ! "$check26_bash" -n "$check26_test" 2>"$check26_out"; then
            check26_last=$(sed '/^[[:space:]]*$/d' "$check26_out" | tail -n 1)
            fail "$check26_name has a syntax error: ${check26_last:-no output}"
            check26_pass=false
            continue
        fi
        # Job control gives the test its own process group, so a timeout can
        # kill the test and everything it started. GIT_* is unset so a
        # pre-commit hook's GIT_DIR / GIT_INDEX_FILE can't leak into tests.
        set -m
        (
            for check26_var in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do
                unset "$check26_var"
            done
            cd "$PROJECT_ROOT" || exit 2
            [ -n "$check26_shim" ] && PATH="$check26_shim:$PATH"
            exec "$check26_bash" "$check26_test"
        ) >"$check26_out" 2>&1 </dev/null &
        check26_pid=$!
        set +m
        check26_waited=0
        while kill -0 "$check26_pid" 2>/dev/null && [ "$check26_waited" -lt 120 ]; do
            sleep 1
            check26_waited=$((check26_waited + 1))
        done
        if kill -0 "$check26_pid" 2>/dev/null; then
            # The group redirect also silences bash's "Terminated" job notice.
            {
                kill -TERM -- "-$check26_pid"
                sleep 2
                kill -KILL -- "-$check26_pid"
                wait "$check26_pid"
            } 2>/dev/null
            check26_pid=""
            fail "$check26_name timed out after 120 s"
            check26_pass=false
            continue
        fi
        wait "$check26_pid" 2>/dev/null
        check26_rc=$?
        check26_pid=""
        [ "$check26_rc" -eq 0 ] && continue
        check26_last=$(sed '/^[[:space:]]*$/d' "$check26_out" | tail -n 1)
        if [ "$check26_rc" -eq 2 ]; then
            warn "$check26_name could not run: ${check26_last:-no output}"
            check26_warns=$((check26_warns + 1))
        else
            fail "$check26_name failed: ${check26_last:-no output}"
            check26_pass=false
        fi
    done
    trap - INT TERM
    [ -n "$check26_out" ] && rm -f "$check26_out"
    [ -n "$check26_shim" ] && rm -rf "$check26_shim"
    unset VALIDATE_RUNNING_TESTS
    if $check26_pass; then
        if [ "$check26_warns" -eq 0 ]; then
            pass "All $check26_count regression test(s) pass"
        else
            pass "$((check26_count - check26_warns)) of $check26_count regression test(s) run and pass; $check26_warns could not run (see WARN above)"
        fi
    fi
fi
echo ""

# The sub-agent guard is the hook backstop for depth 1: it must be tracked and
# registered under PreToolUse for each tool it blocks (matcher split on `|`).
echo "--- Check 27: Sub-agent guard hook (tracked, registered for Agent, Task, Bash, context-mode shell tools and session tools) ---"
check27_pass=true
check27_rel=".claude/hooks/subagent-session-guard.sh"
if [ ! -f "$PROJECT_ROOT/$check27_rel" ]; then
    fail "$check27_rel missing — sub-agents can dispatch and start sessions unchecked"
    check27_pass=false
elif [ -z "$(git -C "$PROJECT_ROOT" ls-files -- "$check27_rel" 2>/dev/null)" ]; then
    fail "$check27_rel is not tracked — it will not ship"
    check27_pass=false
fi

if [ ! -f "$SETTINGS_FILE" ]; then
    fail "settings.json missing — cannot confirm the sub-agent guard is registered"
    check27_pass=false
elif command -v jq >/dev/null 2>&1; then
    for check27_tool in Agent Task Bash mcp__plugin_context-mode_context-mode__ctx_execute mcp__plugin_context-mode_context-mode__ctx_batch mcp__ccd_session__start_session mcp__ccd_session__hand_off_to_session; do
        if [ -z "$(jq -r --arg t "$check27_tool" '
              .hooks.PreToolUse[]? | select((.matcher // "") | split("|") | index($t))
              | .hooks[]?.command // empty' "$SETTINGS_FILE" 2>/dev/null | grep -F "subagent-session-guard.sh")" ]; then
            fail "settings.json does not register subagent-session-guard.sh under hooks.PreToolUse for $check27_tool"
            check27_pass=false
        fi
    done
elif ! grep -qF "subagent-session-guard.sh" "$SETTINGS_FILE"; then
    fail "settings.json does not mention subagent-session-guard.sh (grep fallback; jq unavailable)"
    check27_pass=false
fi

$check27_pass && pass "sub-agent guard tracked and registered for Agent, Task, Bash, ctx_execute, ctx_batch and the session tools"
echo ""

# The redact test feeds key-shaped strings through the redactor, so it must
# only ever hold fakes: a token prefix followed by 16+ key characters has to be
# x/X plus separators. A literal `token` straight after the x-run is the file's
# own `...xtoken=` edge case; the two named strings are its deliberate
# not-a-key cases.
echo "--- Check 28: Fake keys in redact-regression.sh stay fake (x/X only) ---"
check28_rel="Vault/Scripts/tests/redact-regression.sh"
check28_prefix='(sk-ant-api03-|sk-ant-|sk-proj-|sk-or-v1-|sk-|sk_live_|ghp_|github_pat_|glpat-|AKIA|AIza|GOCSPX-|xoxb-|hf_|npm_|ntn_|secret_|pk_[0-9]+_|figd_|eyJ|1//)'
if [ ! -f "$PROJECT_ROOT/$check28_rel" ]; then
    fail "$check28_rel missing — cannot confirm its keys are fake"
else
    check28_bad=$(grep -noE "${check28_prefix}[A-Za-z0-9_-]{16,}" "$PROJECT_ROOT/$check28_rel" \
        | grep -vE "^[0-9]+:${check28_prefix}[xX_-]+(token)?\$" \
        | grep -vE "^[0-9]+:(hf_hub_download_with_a_very_long_function_name|sk-proj-name-is-a-slug-not-a-key)\$")
    if [ -n "$check28_bad" ]; then
        while IFS= read -r check28_line; do
            fail "$check28_rel:${check28_line%%:*} has a key-shaped run that is not all x/X — use a fake like sk-ant-xxxxxxxxxxxxxxxx"
        done <<< "$check28_bad"
    else
        pass "every key-shaped run in $check28_rel is x/X only"
    fi
fi
echo ""

# Portability bans are read from a tab-separated list (file glob, ERE, reason),
# so the banned patterns never appear in this file. A glob of * means every
# tracked .sh file. Comment lines in the scanned files are skipped.
echo "--- Check 29: Portability bans in tracked .sh files ---"
check29_pass=true
check29_rel="Vault/Scripts/lib/portability-bans.tsv"
check29_tab=$(printf '\t')
check29_rows=0
check29_files=$(git -C "$PROJECT_ROOT" ls-files -- '*.sh' 2>/dev/null)
if [ ! -s "$PROJECT_ROOT/$check29_rel" ]; then
    fail "$check29_rel missing or empty — portability bans not checked"
    check29_pass=false
elif [ -z "$check29_files" ]; then
    fail "git ls-files found no tracked .sh files — portability bans not checked"
    check29_pass=false
else
    check29_n=0
    while IFS= read -r check29_line || [ -n "$check29_line" ]; do
        check29_n=$((check29_n + 1))
        case "$check29_line" in ''|'#'*) continue ;; esac
        check29_tabs=${check29_line//[!$check29_tab]/}
        check29_glob=${check29_line%%"$check29_tab"*}
        check29_rest=${check29_line#*"$check29_tab"}
        check29_pat=${check29_rest%%"$check29_tab"*}
        check29_reason=${check29_rest#*"$check29_tab"}
        if [ "${#check29_tabs}" -ne 2 ] || [ -z "$check29_glob" ] || [ -z "$check29_pat" ] || [ -z "$check29_reason" ]; then
            fail "$check29_rel:$check29_n is not three tab-separated fields (file glob, ERE pattern, reason)"
            check29_pass=false
            continue
        fi
        echo "" | grep -E -e "$check29_pat" >/dev/null 2>&1
        if [ $? -eq 2 ]; then
            fail "$check29_rel:$check29_n has an invalid ERE pattern"
            check29_pass=false
            continue
        fi
        check29_rows=$((check29_rows + 1))
        check29_named=false
        while IFS= read -r check29_file; do
            case "$check29_file" in $check29_glob) ;; *) continue ;; esac
            check29_named=true
            [ -f "$PROJECT_ROOT/$check29_file" ] || continue
            while IFS= read -r check29_hit; do
                [ -n "$check29_hit" ] || continue
                fail "$check29_file:${check29_hit%%:*} — $check29_reason"
                check29_pass=false
            done < <(grep -nE -e "$check29_pat" "$PROJECT_ROOT/$check29_file" | grep -vE '^[0-9]+:[[:space:]]*#')
        done <<< "$check29_files"
        if ! $check29_named; then
            fail "$check29_rel:$check29_n names '$check29_glob', which matches no tracked .sh file"
            check29_pass=false
        fi
    done < "$PROJECT_ROOT/$check29_rel"
    if [ "$check29_rows" -eq 0 ]; then
        fail "$check29_rel has no ban rows"
        check29_pass=false
    fi
fi
$check29_pass && pass "no tracked .sh file uses a banned pattern ($check29_rows bans in $check29_rel)"
echo ""

# Two folder indexes must match their folders. Resources/Research/README.md has
# one table whose first column is Brief: one row per .md brief in the folder
# (tracked or untracked-not-ignored, as Check 6 lists them, so a new brief is
# caught before git add) and a Status word from a fixed set.
# Vault/Scripts/README.md names every tracked file directly in Vault/Scripts/,
# lib/ and tests/ in the first column of some table. Deeper subfolders are out
# of scope. A name counts when it is the first backticked span in the cell.
echo "--- Check 30: Folder indexes list every file (Resources/Research, Vault/Scripts) ---"
check30_pass=true
check30_us=$(printf '\037')

# check30_rows FILE BRIEF_ONLY: prints one line per table row, fields split
# by the unit separator (a tab would let read merge an empty cell),
# outside code fences: R, line number, first cell, Status cell. With
# BRIEF_ONLY=1 only tables headed Brief count, and each such header prints
# T, line number and whether it has a Status column.
check30_rows() {
    awk -F'|' -v brief="$2" '
        function trim(s) { gsub(/^[ \t]+|[ \t]+$/, "", s); return s }
        { sub(/\r$/, "") }
        /^[ \t]*(```|~~~)/ { fence = !fence; row = 0; next }
        fence || !/^[ \t]*\|/ { row = 0; next }
        {
            row++
            if (row == 1) {
                keep = !brief || trim($2) == "Brief"
                scol = 0
                for (i = 2; i <= NF; i++) if (trim($i) == "Status") scol = i
                if (brief && keep) print "T\037" NR "\037" (scol ? "status" : "")
                next
            }
            if (row == 2 && $0 ~ /^[ \t|:-]+$/) next
            if (keep) print "R\037" NR "\037" trim($2) "\037" (scol ? trim($scol) : "")
        }
    ' "$1"
}

# check30_name CELL: prints the first backticked span in CELL, or nothing.
check30_name() {
    case "$1" in
        *\`*\`*) check30_n=${1#*\`}; printf '%s' "${check30_n%%\`*}" ;;
    esac
}

check30_rel="Resources/Research/README.md"
if ! check30_list=$(git -C "$PROJECT_ROOT" ls-files --cached --others --exclude-standard -- 'Resources/Research/*.md' 2>/dev/null); then
    fail "git ls-files could not list Resources/Research/ — research index not checked"
    check30_pass=false
elif [ ! -f "$PROJECT_ROOT/$check30_rel" ]; then
    fail "$check30_rel missing — the research briefs have no index"
    check30_pass=false
else
    check30_briefs=""
    while IFS= read -r check30_f; do
        check30_f=${check30_f#Resources/Research/}
        case "$check30_f" in ''|*/*|README.md) continue ;; esac
        [ -f "$PROJECT_ROOT/Resources/Research/$check30_f" ] || continue
        check30_briefs="$check30_briefs$check30_f
"
    done <<< "$check30_list"
    check30_names=""
    check30_tables=0
    while IFS="$check30_us" read -r check30_kind check30_line check30_cell check30_status; do
        case "$check30_kind" in
            T)
                check30_tables=$((check30_tables + 1))
                if [ -z "$check30_cell" ]; then
                    fail "$check30_rel:$check30_line has a Brief table with no Status column"
                    check30_pass=false
                fi
                continue ;;
            R) ;;
            *) continue ;;
        esac
        check30_b=$(check30_name "$check30_cell")
        if [ -z "$check30_b" ]; then
            fail "$check30_rel:$check30_line has no backticked file name in its first column"
            check30_pass=false
            continue
        fi
        check30_names="$check30_names$check30_b
"
        if ! printf '%s' "$check30_briefs" | grep -Fxq -- "$check30_b"; then
            fail "$check30_rel:$check30_line names $check30_b, which is not a brief in Resources/Research/"
            check30_pass=false
        fi
        check30_status=${check30_status//\`/}
        case "$check30_status" in
            active|folded|candidate|unknown) ;;
            *)
                fail "$check30_rel:$check30_line has status '$check30_status' for $check30_b — use active, folded, candidate or unknown"
                check30_pass=false ;;
        esac
    done < <(check30_rows "$PROJECT_ROOT/$check30_rel" 1)
    if [ "$check30_tables" -eq 0 ]; then
        fail "$check30_rel has no table whose first column is Brief"
        check30_pass=false
    fi
    while IFS= read -r check30_b; do
        [ -n "$check30_b" ] || continue
        fail "$check30_rel lists $check30_b more than once"
        check30_pass=false
    done < <(printf '%s' "$check30_names" | LC_ALL=C sort | uniq -d)
    while IFS= read -r check30_f; do
        [ -n "$check30_f" ] || continue
        if ! printf '%s' "$check30_names" | grep -Fxq -- "$check30_f"; then
            fail "$check30_rel has no row for $check30_f"
            check30_pass=false
        fi
    done <<< "$check30_briefs"
fi

check30_rel="Vault/Scripts/README.md"
if ! check30_list=$(git -C "$PROJECT_ROOT" ls-files -- Vault/Scripts 2>/dev/null); then
    fail "git ls-files could not list Vault/Scripts/ — scripts index not checked"
    check30_pass=false
elif [ ! -f "$PROJECT_ROOT/$check30_rel" ]; then
    fail "$check30_rel missing — the scripts have no index"
    check30_pass=false
else
    check30_names=""
    while IFS="$check30_us" read -r check30_kind check30_line check30_cell check30_status; do
        [ "$check30_kind" = R ] || continue
        check30_b=$(check30_name "$check30_cell")
        [ -n "$check30_b" ] || continue
        check30_names="$check30_names$check30_b
"
        if [ ! -f "$PROJECT_ROOT/Vault/Scripts/$check30_b" ] && [ ! -f "$PROJECT_ROOT/Vault/Scripts/lib/$check30_b" ] \
            && [ ! -f "$PROJECT_ROOT/Vault/Scripts/tests/$check30_b" ]; then
            fail "$check30_rel:$check30_line names $check30_b, which is not a file in Vault/Scripts/, lib/ or tests/"
            check30_pass=false
        fi
    done < <(check30_rows "$PROJECT_ROOT/$check30_rel" 0)
    while IFS= read -r check30_f; do
        check30_f=${check30_f#Vault/Scripts/}
        case "$check30_f" in
            ''|README.md|*/*/*) continue ;;
            */*) case "$check30_f" in lib/*|tests/*) ;; *) continue ;; esac ;;
        esac
        [ -f "$PROJECT_ROOT/Vault/Scripts/$check30_f" ] || continue
        if ! printf '%s' "$check30_names" | grep -Fxq -e "${check30_f##*/}" -e "$check30_f"; then
            fail "$check30_rel has no row for $check30_f"
            check30_pass=false
        fi
    done <<< "$check30_list"
fi

$check30_pass && pass "Resources/Research/README.md and Vault/Scripts/README.md list every file in their folders"
echo ""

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
