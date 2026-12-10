#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
MAP_FILE="$PROJECT_ROOT/Vault/Memory/theme-name-map.md"
AGENTS_DIR="$PROJECT_ROOT/.claude/agents"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

if [ ! -f "$MAP_FILE" ]; then
    echo -e "${RED}✗ Error: Map file not found at $MAP_FILE${NC}"
    exit 1
fi

if [ ! -d "$AGENTS_DIR" ]; then
    echo -e "${RED}✗ Error: Agents directory not found at $AGENTS_DIR${NC}"
    exit 1
fi

echo "Syncing theme map to persona files in $AGENTS_DIR ..."
echo ""

synced_count=0
already_synced=0
error_count=0

source "$SCRIPT_DIR/lib/map-parse.sh"

rewrite_h1() {
    local existing="$1"
    local new_name="$2"
    local body="${existing#\# }"
    if [[ "$body" != *" — "* ]]; then
        return 1
    fi
    local tail="${body#*— }"
    echo "# ${new_name} — ${tail}"
    return 0
}

yaml_lines=$(load_yaml_lines "$MAP_FILE")

while IFS= read -r line; do
    [[ -z "$line" || "$line" == \#* ]] && continue

    line="${line%%#*}"

    role_token=$(trim "${line%%:*}")
    role_name=$(trim "${line#*:}")

    [[ "$role_token" == "Studio" ]] && continue

    if [[ "$role_token" == "Orchestrator" ]]; then
        echo -e "${GREEN}✓ Skipped: Orchestrator (no agent file by design)${NC}"
        continue
    fi

    if [ -z "$role_name" ]; then
        echo -e "${YELLOW}⚠ Warning: Empty name for role token '$role_token' in map — H1 not rewritten${NC}"
        ((error_count++))
        continue
    fi

    agent_filename=$(get_file_for_token "$role_token")

    if [ -z "$agent_filename" ]; then
        echo -e "${YELLOW}⚠ Warning: No file mapping found for role token '$role_token' in map's path table${NC}"
        ((error_count++))
        continue
    fi

    found_file="$AGENTS_DIR/$agent_filename"

    if [ ! -f "$found_file" ]; then
        echo -e "${YELLOW}⚠ Warning: Persona file not found at $found_file${NC}"
        ((error_count++))
        continue
    fi

    current_h1=$(grep -m1 '^# ' "$found_file")
    if [ -z "$current_h1" ]; then
        echo -e "${YELLOW}⚠ Warning: No H1 found in $agent_filename${NC}"
        ((error_count++))
        continue
    fi

    expected_h1=$(rewrite_h1 "$current_h1" "$role_name") || {
        echo -e "${YELLOW}⚠ Warning: H1 in $agent_filename does not match 'Name — Role Label' shape: '$current_h1'${NC}"
        ((error_count++))
        continue
    }

    if [ "$current_h1" != "$expected_h1" ]; then
        python3 - "$found_file" "$current_h1" "$expected_h1" <<'PY'
import sys, pathlib
path = pathlib.Path(sys.argv[1])
old = sys.argv[2]
new = sys.argv[3]
text = path.read_text(encoding="utf-8")
# Replace only the first occurrence
idx = text.find(old)
if idx == -1:
    sys.exit(2)
path.write_text(text[:idx] + new + text[idx + len(old):], encoding="utf-8")
PY
        if [ $? -ne 0 ]; then
            echo -e "${YELLOW}⚠ Warning: Failed to rewrite H1 in $agent_filename${NC}"
            ((error_count++))
            continue
        fi
        echo -e "${GREEN}✓ Updated: $role_token → $role_name ($agent_filename)${NC}"
        ((synced_count++))
    else
        echo -e "${GREEN}✓ In sync: $role_token → $role_name${NC}"
        ((already_synced++))
    fi
done <<< "$yaml_lines"

echo ""
echo "Summary:"
echo "  Updated: $synced_count"
echo "  Already synced: $already_synced"
if [ $error_count -gt 0 ]; then
    echo -e "  ${RED}Errors: $error_count${NC}"
fi

if [ $error_count -eq 0 ]; then
    echo -e "${GREEN}✓ Sync complete!${NC}"
    exit 0
else
    echo -e "${RED}✗ Sync completed with errors.${NC}"
    exit 1
fi
