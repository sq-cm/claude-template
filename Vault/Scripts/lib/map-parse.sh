#!/usr/bin/env bash

trim() {
    local s="$1"
    s="${s#"${s%%[![:space:]]*}"}"
    s="${s%"${s##*[![:space:]]}"}"
    printf '%s' "$s"
}

load_yaml_lines() {
    sed -n '/```yaml/,/```/p' "$1" | grep -v '```' | grep -E '^[A-Za-z][A-Za-z0-9_]*:'
}

get_yaml_tokens() {
    echo "$yaml_lines" | while IFS= read -r line; do
        [[ -z "$line" || "$line" == \#* ]] && continue
        line="${line%%#*}"
        token=$(trim "${line%%:*}")
        [[ "$token" == "Studio" ]] && continue
        [[ "$token" == "Orchestrator" ]] && continue
        echo "$token"
    done
}

get_path_table_files() {
    awk -F'|' '
        $0 ~ /\.md`/ {
            f = $3; gsub(/^[ \t]+|[ \t]+$/, "", f); gsub(/`/, "", f)
            if (f != "") print f
        }
    ' "$MAP_FILE"
}

get_path_table_tokens() {
    awk -F'|' '
        $0 ~ /\.md`/ {
            t = $2; gsub(/^[ \t]+|[ \t]+$/, "", t)
            if (t != "") print t
        }
    ' "$MAP_FILE"
}

get_file_for_token() {
    local token="$1"
    awk -F'|' -v tok="$token" '
        $0 ~ /\.md`/ {
            t = $2; gsub(/^[ \t]+|[ \t]+$/, "", t)
            f = $3; gsub(/^[ \t]+|[ \t]+$/, "", f); gsub(/`/, "", f)
            if (t == tok) { print f; exit }
        }
    ' "$MAP_FILE"
}
