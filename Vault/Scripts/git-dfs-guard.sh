#!/usr/bin/env bash
#
# git-dfs-guard.sh — self-healing DFS collision guard
#
# Google-Drive (and similar DFS/cloud-sync) mounts duplicate files under a
# " N" suffix (space + one or more digits) when two processes write the same
# path concurrently, e.g. `advisor 2`, `.mcp 2.json`. Inside `.git/refs` these
# duplicates are invalid ref names (spaces are illegal), so `git fetch` aborts
# with `fatal: bad object refs/remotes/origin/advisor 2/...`. Untracked,
# not-ignored " N" files in the worktree also trip the `git status
# --porcelain` clean-tree gate in Vault/Scripts/update.sh.
#
# This script runs two passes and self-no-ops on non-DFS clones.
#
# Pass 1 — junk refs: deletes a " N"-suffixed entry (file OR directory —
#          DFS can duplicate a whole ref directory, e.g.
#          `refs/remotes/origin/advisor 2/`) under the git refs directory
#          ONLY when its twin base entry (same name minus the suffix, in
#          the same parent) also exists. Under refs/remotes/, or as a
#          duplicate of refs/remotes itself (`refs/remotes 2/`), the
#          duplicate is deleted outright (the next `git fetch` restores
#          remote refs).
#          Anywhere else (heads, tags, ...) it is deleted only when it is
#          identical to its twin: file vs file by `cmp -s`, directory vs
#          directory by `diff -rq`. A mixed file/directory pair, or any
#          difference, is kept and reported with a `kept <path>` line, so a
#          newer commit SHA in `refs/heads/local/main 2` is never discarded.
# Pass 2 — twin duplicates: deletes a " N"-suffixed worktree file ONLY
#          when its twin base file also exists AND the " N" file is
#          untracked and not git-ignored (`git ls-files --others
#          --exclude-standard`) — the only files that can trip the
#          clean-tree gate. An untracked, not-ignored symlink duplicate is
#          removed the same way: only the link goes, never its target.
#          Git-ignored trees (Projects/, Inbox/, Chats/, Vault/Plans/,
#          Vault/Logs/Handoffs/, Vault/Logs/Sessions/, Vault/Logs/Palace/)
#          and nested clones under Resources/Git/ are never touched.
#          Tracked files are never touched.
#
# Summary line. When nothing was kept, the last line is exactly
# `git-dfs-guard: removed J junk refs, T twin duplicates`. When Pass 1 kept
# one or more refs, it reads `removed J junk refs (kept K that differ from
# their twin), T twin duplicates`, so it never contains the 0/0 no-op text
# that .claude/hooks/update-check.sh skips logging on.
#
# RESIDUAL RISK — READ BEFORE RELYING ON THIS SCRIPT:
#   Pass 2 cannot distinguish a DFS-duplicated file from a legitimately
#   named, untracked, not-ignored file that happens to match the pattern
#   "<base> N.<ext>" when a twin "<base>.<ext>" also exists. Such a file
#   WILL be deleted, with no content check. This is an accepted trade-off:
#   the pattern is narrow (space + digits, twin-must-exist, untracked and
#   not ignored), and such a file would block `/update` anyway.
#
#   Wiring and silence. Invoked from a SessionStart hook
#   (.claude/hooks/update-check.sh) and from Vault/Scripts/update.sh. On the
#   SessionStart path it only runs once local/main and main both exist (i.e.
#   after /onboard) and is then throttled to once per 24h, so the earliest
#   possible delete is session two on a later day. Either way, its output is
#   appended to Vault/Memory/update-check-errors.md and never shown to the
#   user — a deletion is silent unless someone reads that log.
#
# POSIX/bash 3.2 compatible. Portable across macOS BSD `find` and GNU
# `find` — uses only `-type f`/`-type d`, `-mindepth`, and `-print0`, no
# `-printf`.

set -eu

# Work from the repo root so relative paths behave predictably.
toplevel="$(git rev-parse --show-toplevel 2>/dev/null)" || {
    echo "git-dfs-guard: not a git repository — skipping" >&2
    exit 0
}
cd "$toplevel"

junk_count=0
twin_count=0
kept_count=0

# Succeeds only when both paths are files with identical bytes, or both are
# directories with identical trees. Called as an `if` condition, so a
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

# ---------------------------------------------------------------------------
# Pass 1 — junk refs
# ---------------------------------------------------------------------------

refs_dir="$(git rev-parse --git-path refs 2>/dev/null)" || refs_dir=""

if [ -n "$refs_dir" ] && [ -d "$refs_dir" ]; then
    # Materialise the full listing (files AND directories, any depth) to a
    # temp file first — NOT a streamed pipe — so that when a matched
    # directory is rm -rf'd mid-loop, entries already queued for its
    # now-deleted children are simply skipped via the `[ -e ]` guard below,
    # rather than racing a still-running `find`.
    refs_list="$(mktemp)"
    trap 'rm -f "$refs_list"' EXIT
    find "$refs_dir" -mindepth 1 \( -type f -o -type d \) -print0 > "$refs_list"

    while IFS= read -r -d '' ref_entry; do
        # Skip entries already removed as part of an ancestor directory
        # deleted earlier in this same loop.
        [ -e "$ref_entry" ] || continue

        base_name="${ref_entry##*/}"
        dir_name="${ref_entry%/*}"

        # Match a trailing " N" suffix (space + one or more digits) on the
        # basename of THIS path component — refs have no file extension to
        # preserve, and the suffix may land on a directory or a leaf file.
        if [[ "$base_name" =~ ^(.+)\ [0-9]+$ ]]; then
            twin_base="${BASH_REMATCH[1]}"
            twin_path="$dir_name/$twin_base"
            if [ -e "$twin_path" ]; then
                # Remote refs are refetched; branch and tag duplicates are
                # removed only when identical to their twin.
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

# ---------------------------------------------------------------------------
# Pass 2 — untracked worktree twin duplicates
# ---------------------------------------------------------------------------

# Untracked, not-ignored files only, as repo-root-relative paths.
while IFS= read -r -d '' rel; do
    base_name="${rel##*/}"
    dir_name="${rel%/*}"
    if [ "$dir_name" = "$rel" ]; then
        dir_name="."
    fi

    # Split basename into stem + extension, splitting on the LAST dot only
    # (never the first — preserves leading-dot dotfiles and multi-dot names).
    case "$base_name" in
        .*)
            case "${base_name#.}" in
                *.*)
                    # Dotfile WITH a further extension, e.g. ".mcp 2.json".
                    ext=".${base_name##*.}"
                    stem="${base_name%.*}"
                    ;;
                *)
                    # Dotfile with only its leading dot, e.g. ".mcp 2" — no
                    # extension to split off.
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
            # No dot at all.
            stem="$base_name"
            ext=""
            ;;
    esac

    # Strip a trailing " N" suffix from the STEM only.
    if [[ "$stem" =~ ^(.+)\ [0-9]+$ ]]; then
        base_stem="${BASH_REMATCH[1]}"
        twin_name="${base_stem}${ext}"
        if [ "$dir_name" = "." ]; then
            twin_path="$twin_name"
        else
            twin_path="$dir_name/$twin_name"
        fi

        if [ -f "$twin_path" ]; then
            rm -f -- "$rel"
            twin_count=$((twin_count + 1))
        fi
    fi
done < <(git ls-files --others --exclude-standard -z)

if [ "$kept_count" -eq 0 ]; then
    echo "git-dfs-guard: removed $junk_count junk refs, $twin_count twin duplicates"
else
    echo "git-dfs-guard: removed $junk_count junk refs (kept $kept_count that differ from their twin), $twin_count twin duplicates"
fi
