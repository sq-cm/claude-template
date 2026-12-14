#!/usr/bin/env bash
# Prints the injected size of a file in bytes, with HTML comments stripped.
# Shared by validate.sh Check 15 and /memory-reconcile step 9.
# Usage: context-size.sh FILE. Exit 2 if perl is missing or FILE is unreadable.

command -v perl >/dev/null 2>&1 || { echo "context-size.sh: perl not found" >&2; exit 2; }
[ -f "${1:-}" ] && [ -r "$1" ] || { echo "context-size.sh: cannot read '${1:-}'" >&2; exit 2; }

perl -0777 -pe 's/<!--.*?-->//gs' "$1" | wc -c | tr -d '[:space:]'
echo
