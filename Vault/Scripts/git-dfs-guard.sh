#!/usr/bin/env bash
# Google-Drive (and similar DFS/cloud-sync) mounts duplicate files under a
# " N" suffix (space + one or more digits) when two processes write the same
# path concurrently, e.g. `advisor 2`, `.mcp 2.json` (not in Google's docs;
# observed in this vault). Inside `.git/refs` these
# duplicates are invalid ref names (spaces are illegal), so `git fetch` aborts
# with `fatal: bad object refs/remotes/origin/advisor 2/...`.

set -eu

toplevel="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo "git-dfs-guard: not a git repository — skipping" >&2
    exit 0
}
cd "$toplevel"

junk_count=0
twin_count=0
kept_count=0

# Called as an `if` condition, so a
# non-zero `cmp`/`diff` never trips `set -e`.
identical() {
    if [ -f "$1" ] && [ -f "$2" ]; then
        cmp -s -- "$1" "$2"
    elif [ -d "$1" ] && [ -d "$2" ]; then
        diff -rq -- "$1" "$2" >/dev/null 2>&1
    else
        return 1
    fi
}

refs_dir="$(git rev-parse --git-path refs 2>/dev/null)" || refs_dir=""

if [ -n "$refs_dir" ] && [ -d "$refs_dir" ]; then
    refs_list="$(mktemp)"
    trap 'rm -f "$refs_list"' EXIT
    find "$refs_dir" -mindepth 1 \( -type f -o -type d \) -print0 > "$refs_list"

    while IFS= read -r -d '' ref_entry; do
        [ -e "$ref_entry" ] || continue

        base_name="${ref_entry##*/}"
        dir_name="${ref_entry%/*}"

        if [[ "$base_name" =~ ^(.+)\ [0-9]+$ ]]; then
            twin_base="${BASH_REMATCH[1]}"
            twin_path="$dir_name/$twin_base"
            if [ -e "$twin_path" ]; then
                case "$ref_entry" in
                    "$refs_dir"/remotes/* | "$refs_dir"/remotes\ [0-9]*) ;;
                    *)
                        if ! identical "$ref_entry" "$twin_path"; then
                            echo "git-dfs-guard: kept ${ref_entry#"$refs_dir"/} — differs from its twin; check which commit is right"
                            kept_count=$((kept_count + 1))
                            continue
                        fi
                        ;;
                esac
                rm -rf -- "$ref_entry"
                junk_count=$((junk_count + 1))
            fi
        fi
    done < "$refs_list"

    rm -f "$refs_list"
    trap - EXIT
fi

while IFS= read -r -d '' rel; do
    base_name="${rel##*/}"
    dir_name="${rel%/*}"
    if [ "$dir_name" = "$rel" ]; then
        dir_name="."
    fi

    case "$base_name" in
        .*)
            case "${base_name#.}" in
                *.*)
                    ext=".${base_name##*.}"
                    stem="${base_name%.*}"
                    ;;
                *)
                    stem="$base_name"
                    ext=""
                    ;;
            esac
            ;;
        *.*)
            ext=".${base_name##*.}"
            stem="${base_name%.*}"
            ;;
        *)
            stem="$base_name"
            ext=""
            ;;
    esac

    if [[ "$stem" =~ ^(.+)\ [0-9]+$ ]]; then
        base_stem="${BASH_REMATCH[1]}"
        twin_name="${base_stem}${ext}"
        if [ "$dir_name" = "." ]; then
            twin_path="$twin_name"
        else
            twin_path="$dir_name/$twin_name"
        fi

        if [ -f "$twin_path" ]; then
            if ! identical "$rel" "$twin_path"; then
                echo "git-dfs-guard: kept $rel — differs from $twin_path; compare the two, keep the right one and delete the other"
                kept_count=$((kept_count + 1))
                continue
            fi
            rm -f -- "$rel"
            twin_count=$((twin_count + 1))
        fi
    fi
done < <(git ls-files --others --exclude-standard -z)

if [ "$kept_count" -eq 0 ]; then
    echo "git-dfs-guard: removed $junk_count junk refs, $twin_count twin duplicates"
else
    echo "git-dfs-guard: removed $junk_count junk refs, $twin_count twin duplicates; kept $kept_count that differ"
fi
