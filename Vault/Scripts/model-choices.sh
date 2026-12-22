#!/usr/bin/env bash
# Per-clone model and effort choices for persona files (plan 242).
#
# Choices live in Vault/Config/model-choices.local.md (git-ignored), one
# "<RoleToken>: <model> <effort>" line per persona. Lines not starting with
# "<letters>:" are ignored, so prose, "#" comments and ```yaml fences are fine.
# A token maps to .claude/agents/<kebab-case>.md, acronyms flattened
# (QAComplianceReviewer -> qa-compliance-reviewer).
#
#   apply                         write each choice into its persona file's
#                                 frontmatter and mark it skip-worktree, so
#                                 git status and the dirty-tree check never see it
#   unapply                       clear skip-worktree and restore the tracked file
#   status                        show template value and local choice per persona
#   notices <old-rev> <new-rev>   one NOTICE line per kept choice whose template
#                                 model: or effort: changed between the two revs
#   set <Token> <model> <effort>  record a choice, then apply
#                                 (apply and set's apply step do nothing while a
#                                 rebase, merge, cherry-pick or revert is running)
#   set <Token> default           remove the choice, then apply
#                                 (set also repairs a file with invalid lines,
#                                 one persona at a time: it saves its own change,
#                                 then exits 2 naming any line still invalid)
#
# Any persona file with skip-worktree set is treated as applied by this script;
# nothing else in the vault sets that flag on .claude/agents/.
#
# Exit: 0 ok, 2 bad usage or invalid choice, 3 unapply refused, 1 other.
# Turn it off: delete the choices file and run "model-choices.sh apply"
# (or "unapply"); the persona files go back to the template values.

set -u

ALLOWED_MODELS="claude-sonnet-5-6 claude-opus-5-6 claude-fable-5-2"
ALLOWED_EFFORTS="low medium high xhigh max"
CHOICES_REL="Vault/Config/model-choices.local.md"
AGENTS_REL=".claude/agents"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
cd "$ROOT" || exit 1
git rev-parse --git-dir >/dev/null 2>&1 || { echo "model-choices: $ROOT is not a git repository" >&2; exit 1; }

TMP=$(mktemp -d "${TMPDIR:-/tmp}/model-choices.XXXXXX") || exit 1
trap 'rm -rf "$TMP"' EXIT

usage() {
    echo "usage: model-choices.sh apply | unapply | status | notices <old-rev> <new-rev> | set <Token> <model> <effort> | set <Token> default" >&2
    exit 2
}

in_list() {
    # "a b" would match inside " a b c ".
    case "$1" in *[[:space:]]*) return 1 ;; esac
    case " $2 " in *" $1 "*) return 0 ;; esac
    return 1
}

# QAComplianceReviewer -> qa-compliance-reviewer
slug_of() {
    printf '%s\n' "$1" \
        | sed -e 's/\([a-z0-9]\)\([A-Z]\)/\1-\2/g' -e 's/\([A-Z]\)\([A-Z][a-z]\)/\1-\2/g' \
        | tr '[:upper:]' '[:lower:]'
}

# Prints the persona path for a token, or the reason it is unknown (return 1).
persona_for() {
    [ "$1" = "Orchestrator" ] && { echo "Orchestrator has no persona file"; return 1; }
    local p="$AGENTS_REL/$(slug_of "$1").md"
    [ -n "$(git ls-files -- "$p")" ] || { echo "unknown role token $1 (no tracked $p)"; return 1; }
    echo "$p"
}

is_unmerged() { [ -n "$(git ls-files -u -- "$1")" ]; }

is_flagged() {
    case "$(git ls-files -v -- "$1" | head -n 1)" in [Ss]\ *) return 0 ;; esac
    return 1
}

# Value of a frontmatter key, read from stdin (CRLF-safe).
fm_value() {
    awk -v k="$1" '
        { sub(/\r$/, "") }
        NR == 1 { if ($0 != "---") exit; next }
        /^---$/ { exit }
        index($0, k ":") == 1 {
            v = substr($0, length(k) + 2); gsub(/^[ \t]+|[ \t]+$/, "", v); print v; exit
        }'
}

# Rewrites the frontmatter model: and effort: lines of stdin, keeping each
# line's CR so a CRLF checkout (Windows autocrlf) stays CRLF.
rewrite_fm() {
    awk -v m="$1" -v e="$2" '
        {
            line = $0; cr = ""
            if (sub(/\r$/, "", line)) cr = "\r"
            if (NR == 1 && line == "---") { fm = 1; print; next }
            if (fm == 1) {
                if (line == "---") fm = 2
                else if (line ~ /^model:/) { print "model: " m cr; next }
                else if (line ~ /^effort:/) { print "effort: " e cr; next }
            }
            print
        }'
}

# True when the working file differs from the index blob only in the
# frontmatter model: and effort: lines.
only_model_diff() {
    [ -f "$1" ] || return 1
    git show ":$1" 2>/dev/null | rewrite_fm @ @ | tr -d '\r' > "$TMP/index" || return 1
    rewrite_fm @ @ < "$1" | tr -d '\r' > "$TMP/work"
    cmp -s "$TMP/index" "$TMP/work"
}

# Clear the flag and put the index version back.
restore() {
    git update-index --no-skip-worktree -- "$1" || return 1
    git diff --quiet -- "$1" || git checkout -- "$1"
}

# Parse and validate the whole choices file before anything is written.
# Sets CHOICES to "path<TAB>model<TAB>effort<TAB>token" lines. Returns 2 on
# any invalid line, after naming each one and printing $1, if given, in place
# of "nothing changed".
CHOICES=""
load_choices() {
    CHOICES=""
    [ -f "$CHOICES_REL" ] || return 0
    local n=0 bad=0 line token rest model effort extra p why seen=""
    while IFS= read -r line || [ -n "$line" ]; do
        n=$((n + 1))
        line="${line%$'\r'}"
        printf '%s\n' "$line" | grep -Eq '^[A-Za-z]+:' || continue
        line="${line%%#*}"
        token="${line%%:*}"
        rest="${line#*:}"
        model="" effort="" extra=""
        read -r model effort extra <<EOF
$rest
EOF
        why=""
        if [ -z "$model" ] || [ -z "$effort" ] || [ -n "$extra" ]; then
            why="expected \"<RoleToken>: <model> <effort>\""
        elif ! in_list "$model" "$ALLOWED_MODELS"; then
            why="model $model is not one of: $ALLOWED_MODELS"
        elif ! in_list "$effort" "$ALLOWED_EFFORTS"; then
            why="effort $effort is not one of: $ALLOWED_EFFORTS"
        elif ! p=$(persona_for "$token"); then
            why="$p"
        elif in_list "$p" "$seen"; then
            why="second choice for $p"
        elif ! is_unmerged "$p" && { [ -z "$(git show ":$p" | fm_value model)" ] || [ -z "$(git show ":$p" | fm_value effort)" ]; }; then
            why="$p has no model: and effort: lines in its frontmatter"
        fi
        if [ -n "$why" ]; then
            echo "$CHOICES_REL line $n: $why" >&2
            bad=1
            continue
        fi
        seen="$seen $p"
        CHOICES="$CHOICES$p	$model	$effort	$token
"
    done < "$CHOICES_REL"
    [ "$bad" = 0 ] || { echo "model-choices: ${1:-nothing changed; fix the line(s) above}" >&2; return 2; }
    return 0
}

choice_for() {
    printf '%s' "$CHOICES" | awk -F'\t' -v p="$1" '$1 == p { print $2 " " $3; exit }'
}

persona_files() {
    git ls-files -- "$AGENTS_REL" | grep -E '\.md$' | grep -v '/CLAUDE\.md$' | sort -u
}

# A rebase, merge, cherry-pick or revert resets the tree on --abort and
# refuses to when a persona file is skip-worktree and modified, so apply waits
# until it has finished. Prints why on stderr when one is running.
op_in_progress() {
    local d
    d=$(git rev-parse --git-dir) || return 1
    [ -d "$d/rebase-merge" ] || [ -d "$d/rebase-apply" ] || [ -f "$d/MERGE_HEAD" ] \
        || [ -f "$d/CHERRY_PICK_HEAD" ] || [ -f "$d/REVERT_HEAD" ] || return 1
    echo "model-choices: a rebase, merge, cherry-pick or revert is in progress; choices not applied. They'll be applied next session, or after /update." >&2
}

cmd_apply() {
    load_choices || exit 2
    op_in_progress && exit 0
    local p choice m e tm te
    for p in $(persona_files); do
        choice=$(choice_for "$p")
        if is_unmerged "$p"; then
            if [ -n "$choice" ] || is_flagged "$p"; then
                echo "WARNING: model-choices: $p is in a merge or rebase conflict; skipped" >&2
            fi
            continue
        fi
        tm=$(git show ":$p" | fm_value model)
        te=$(git show ":$p" | fm_value effort)
        m="${choice% *}" e="${choice#* }"
        if [ -z "$choice" ] || { [ "$m" = "$tm" ] && [ "$e" = "$te" ]; }; then
            is_flagged "$p" || continue
            if ! only_model_diff "$p"; then
                echo "WARNING: model-choices: $p has local edits beyond model: and effort:; left as is" >&2
                continue
            fi
            restore "$p" || exit 1
            continue
        fi
        if is_flagged "$p"; then
            if ! only_model_diff "$p"; then
                echo "WARNING: model-choices: $p has local edits beyond model: and effort:; choice not applied" >&2
                continue
            fi
        elif ! git diff --quiet -- "$p"; then
            echo "WARNING: model-choices: $p has uncommitted edits; choice not applied" >&2
            continue
        fi
        # Flag first: a run stopped between the two leaves a flagged file that
        # still matches the index, which the next apply or unapply handles.
        git update-index --skip-worktree -- "$p" || exit 1
        rewrite_fm "$m" "$e" < "$p" > "$TMP/new" || exit 1
        if ! cmp -s "$TMP/new" "$p"; then
            cat "$TMP/new" > "$p.model-choices.tmp" && mv "$p.model-choices.tmp" "$p" || exit 1
        fi
    done
    exit 0
}

cmd_unapply() {
    local p flagged="" refused=0
    for p in $(persona_files); do
        is_flagged "$p" || continue
        if ! only_model_diff "$p"; then
            echo "model-choices: $p differs from the template beyond model: and effort:; refusing to restore it" >&2
            refused=1
        fi
        flagged="$flagged $p"
    done
    if [ "$refused" = 1 ]; then
        echo "model-choices: nothing changed. Save a copy of those edits under Workspace/ or propose them to the template maintainer, then run git update-index --no-skip-worktree <file> and git checkout -- <file>. Only the maintainer can commit them." >&2
        exit 3
    fi
    for p in $flagged; do restore "$p" || exit 1; done
    exit 0
}

cmd_status() {
    load_choices || exit 2
    local p name token tm te choice
    [ -f "$CHOICES_REL" ] || echo "No choices file ($CHOICES_REL); every persona uses the template value."
    for p in $(persona_files); do
        if is_unmerged "$p"; then
            echo "$p: in a merge or rebase conflict"
            continue
        fi
        tm=$(git show ":$p" | fm_value model)
        te=$(git show ":$p" | fm_value effort)
        [ -n "$tm" ] || continue
        token=$(printf '%s' "$CHOICES" | awk -F'\t' -v p="$p" '$1 == p { print $4; exit }')
        if [ -z "$token" ]; then
            name=$(git show ":$p" | fm_value name)
            token=$(printf '%s' "$name" | tr -d ' ')
        fi
        choice=$(choice_for "$p")
        if [ -n "$choice" ]; then
            if is_flagged "$p"; then
                echo "$token: template $tm $te; local $choice (applied)"
            else
                echo "$token: template $tm $te; local $choice (not applied; run model-choices.sh apply)"
            fi
        else
            echo "$token: template $tm $te; no local choice"
        fi
    done
    exit 0
}

# Template model and effort of a persona at a revision (blank when absent there).
template_at() {
    local m e
    m=$(git show "$1:$2" 2>/dev/null | fm_value model)
    e=$(git show "$1:$2" 2>/dev/null | fm_value effort)
    echo "$m $e"
}

cmd_notices() {
    local rev
    for rev in "$1" "$2"; do
        git rev-parse --verify -q "$rev^{commit}" >/dev/null || { echo "model-choices: $rev is not a commit" >&2; exit 2; }
    done
    load_choices || exit 2
    local p m e token old new
    while IFS='	' read -r p m e token; do
        [ -n "$p" ] || continue
        old=$(template_at "$1" "$p")
        new=$(template_at "$2" "$p")
        [ "$old" != "$new" ] && [ "$new" != "$m $e" ] \
            && echo "NOTICE: template default for $token changed from $old to $new; you're keeping $m $e"
    done <<EOF
$CHOICES
EOF
    exit 0
}

cmd_set() {
    [ $# -eq 2 ] || [ $# -eq 3 ] || usage
    local token="$1" model="$2" effort="${3:-}" p why saved
    if [ $# -eq 2 ]; then
        [ "$model" = "default" ] || usage
    else
        in_list "$model" "$ALLOWED_MODELS" || { echo "model-choices: model $model is not one of: $ALLOWED_MODELS" >&2; exit 2; }
        in_list "$effort" "$ALLOWED_EFFORTS" || { echo "model-choices: effort $effort is not one of: $ALLOWED_EFFORTS" >&2; exit 2; }
    fi
    case "$token" in ''|*[!A-Za-z]*) echo "model-choices: role token must be letters only" >&2; exit 2 ;; esac
    if ! p=$(persona_for "$token"); then
        # default may still drop the line of a persona the template has removed.
        why="$p" p=""
        if [ $# -eq 3 ] || ! grep -q "^$token:" "$CHOICES_REL" 2>/dev/null; then
            echo "model-choices: $why" >&2
            exit 2
        fi
    fi

    # Copy every line except existing choices for this persona; then add the
    # new one. The old file may be invalid: set is how a bad line is repaired.
    local line t
    : > "$TMP/choices"
    if [ -f "$CHOICES_REL" ]; then
        while IFS= read -r line || [ -n "$line" ]; do
            t="${line%$'\r'}"
            if printf '%s\n' "$t" | grep -Eq '^[A-Za-z]+:'; then
                t="${t%%:*}"
                [ "$t" = "$token" ] && continue
                [ -n "$p" ] && [ "$(persona_for "$t" 2>/dev/null)" = "$p" ] && continue
            fi
            printf '%s\n' "$line" >> "$TMP/choices"
        done < "$CHOICES_REL"
    else
        [ $# -eq 2 ] && cmd_apply
        mkdir -p "$(dirname "$CHOICES_REL")" || exit 1
        echo "# Per-clone model choices, \"<RoleToken>: <model> <effort>\" per line; git-ignored. Change with Vault/Scripts/model-choices.sh set." > "$TMP/choices"
    fi
    [ $# -eq 3 ] && echo "$token: $model $effort" >> "$TMP/choices"
    cat "$TMP/choices" > "$CHOICES_REL.tmp" && mv "$CHOICES_REL.tmp" "$CHOICES_REL" || exit 1
    saved="saved"
    [ $# -eq 3 ] || saved="removed"
    load_choices "the choice for $token was $saved, but persona files are unchanged until the line(s) above are fixed" || exit 2
    cmd_apply
}

[ $# -ge 1 ] || usage
cmd="$1"; shift
case "$cmd" in
    apply)   [ $# -eq 0 ] || usage; cmd_apply ;;
    unapply) [ $# -eq 0 ] || usage; cmd_unapply ;;
    status)  [ $# -eq 0 ] || usage; cmd_status ;;
    notices) [ $# -eq 2 ] || usage; cmd_notices "$1" "$2" ;;
    set)     cmd_set "$@" ;;
    *)       usage ;;
esac
