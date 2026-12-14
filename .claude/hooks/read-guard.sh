#!/usr/bin/env bash
# Exit 2 blocks the tool call and feeds stderr back to Claude as guidance.
# Bash access is checked by name, so a shell wildcard such as `cat .e?v` or `rg -g '*' --hidden` is not caught.

LIMIT=1000

INPUT=$(cat)

if ! command -v jq >/dev/null 2>&1; then
    _Q='"'
    _RAW=${INPUT//.env.example$_Q/$_Q}
    _RAW=${_RAW//.mcp.json.example$_Q/$_Q}
    case "$_RAW" in
        *.[Ee][Nn][Vv]|*.[Ee][Nn][Vv][![:alnum:]]*|*.[Ee][Nn][Vv][Rr][Cc]*)
            echo "BLOCKED: degraded no-jq check — raw tool input mentions .env or .envrc anywhere; jq is unavailable so this is a conservative substring block rather than the primary parser-based check. (.env.example is the readable exception.)" >&2
            exit 2
            ;;
        *.[Mm][Cc][Pp].[Jj][Ss][Oo][Nn]*)
            echo "BLOCKED: degraded no-jq check — raw tool input mentions .mcp.json anywhere; jq is unavailable so this is a conservative substring block rather than the primary parser-based check. (.mcp.json.example is the readable exception.)" >&2
            exit 2
            ;;
    esac
    exit 0
fi

# Windows silently strips trailing spaces and periods when resolving a path
# component (learn.microsoft.com, file path formats), so a Read of ".env "
# (trailing space) reaches the real .env file even though the literal string
# doesn't match. Trailing spaces and periods, in any mix such as ".env . .",
# are both trimmed here before classifying. The .env.example / .mcp.json.example
# exemption is checked on the untrimmed name: the Bash tokeniser turns
# ".env.example.$X" into ".env.example.", which trimming would make exempt.
# So ".env.example ." blocks too (fail closed).
classify_path() {
    _p=$(printf '%s' "${1:-}" | tr '\\' '/' | tr '[:upper:]' '[:lower:]')
    # Fail closed: non-empty input that lowercases to nothing means tr failed,
    # so the path can't be classified. Every caller blocks on `env`.
    if [ -n "${1:-}" ] && [ -z "$_p" ]; then printf 'env'; return 0; fi
    _base=${_p##*/}
    while :; do
        case "$_p" in
            *[[:space:]]) _p=${_p%?} ;;
            *.) _p=${_p%?} ;;
            *) break ;;
        esac
    done
    _mode=${2:-path}
    [ -n "$_p" ] || return 0
    case "$_base" in
        .env.example|.mcp.json.example) return 0 ;;
    esac
    # set -f disables pathname expansion for the split below. Without it, a
    # component like `*.md` would glob against the current directory and the
    # loop would iterate real filenames instead of the path's own components.
    _oldifs=$IFS
    set -f
    # NTFS "name::$DATA" / "name:stream" opens that file's stream, so ":" counts
    # as a separator: https://learn.microsoft.com/en-us/windows/win32/fileio/file-streams
    IFS='/:'
    for _c in $_p; do
        while :; do
            case "$_c" in
                *[[:space:]]) _c=${_c%?} ;;
                *.) _c=${_c%?} ;;
                *) break ;;
            esac
        done
        case "$_c" in
            .env|.envrc|.envrc[.*_~-]*|.env[.*_~-]*)     IFS=$_oldifs; set +f; printf 'env'; return 0 ;;
            .mcp.json|.mcp.json[.*~]*) IFS=$_oldifs; set +f; printf 'mcp'; return 0 ;;
        esac
        if [ "$_mode" = "glob" ]; then
            case "$_c" in
                *.env|*.envrc|*.envrc[.*~]*|*.env[.*~]*) IFS=$_oldifs; set +f; printf 'env'; return 0 ;;
                *.mcp.json|*.mcp.json[.*~]*) IFS=$_oldifs; set +f; printf 'mcp'; return 0 ;;
            esac
        fi
    done
    IFS=$_oldifs
    set +f
    return 0
}

classify_command() {
    _cc_lc=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
    # Fail closed, as in classify_path: an empty tr result means tr failed.
    if [ -n "${1:-}" ] && [ -z "$_cc_lc" ]; then printf 'env'; return 0; fi
    case "$_cc_lc" in
        *.env*|*.mcp.json*) ;;
        *) return 0 ;;
    esac
    _cc_words=$(printf '%s' "$_cc_lc" | tr ';|&<>(){}$=,@:"`'"'" ' ')
    _cc_oldifs=$IFS
    IFS=$' \t\n'
    # set -f: the split must not glob `*.env` against the working directory.
    set -f
    for _cc_t in $_cc_words; do
        case "$_cc_t" in *.env*|*.mcp.json*) ;; *) continue ;; esac
        _cc_r=$(classify_path "$_cc_t")
        case "$_cc_t" in
            *[*?]*.env*|*[*?]*.mcp.json*) [ -n "$_cc_r" ] || _cc_r=$(classify_path "$_cc_t" glob) ;;
        esac
        if [ -n "$_cc_r" ]; then
            IFS=$_cc_oldifs; set +f; printf '%s' "$_cc_r"; return 0
        fi
    done
    IFS=$_cc_oldifs
    set +f
    return 0
}

# ripgrep -g overrides gitignore and hidden filtering, so a glob is blocked when it would match a secrets file name.
# Match-everything globs (`*`, `src/**`) are blocked by design; leave the glob out instead.
# Rule: after brace expansion and splitting on commas and whitespace, a piece's
# plain ending (text after its last wildcard character) must not end a
# candidate name. The list covers common backup and short env names
# (.env.bak, .env~, .env.prod and so on). Gap that remains: an unusual ending
# such as .env.mine is reachable through `*.mine`.
classify_grep_glob() {
    [ -n "${1:-}" ] || return 0
    _gg_r=$(classify_path "$1" glob)
    if [ -n "$_gg_r" ]; then printf '%s' "$_gg_r"; return 0; fi
    _gg_lc=$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')
    # Fail closed, as in classify_path: an empty tr result means tr failed.
    if [ -z "$_gg_lc" ]; then printf 'env'; return 0; fi
    # Any byte outside printable ASCII blocks, tab and newline included: the
    # Grep tool may split on Unicode whitespace. Newline maps to \001 first so
    # command substitution can't strip it.
    _gg_bad=$(printf '%s' "$1" | LC_ALL=C tr '\n' '\001' | LC_ALL=C tr -d '\040-\176') || { printf 'env'; return 0; }
    if [ -n "$_gg_bad" ]; then printf 'env'; return 0; fi
    _gg_lb='{'
    _gg_rb='}'
    _gg_wc='[]*?[{}\\]'
    # An escape or a class can hide a brace from the expander below
    # (`{.env,a\}b\{d}`), so braces next to either block.
    case "$_gg_lc" in
        *"$_gg_lb"*|*"$_gg_rb"*)
            case "$_gg_lc" in *'\'*|*'['*) printf 'env'; return 0 ;; esac
            ;;
    esac
    # A comma or space inside a class (`[.,x]env`) would be split mid-class
    # below, so a class next to either blocks.
    case "$_gg_lc" in
        *'['*)
            case "$_gg_lc" in *,*|*[[:space:]]*) printf 'env'; return 0 ;; esac
            ;;
    esac
    # Expand braces innermost-first: the text before the first `}` holds the
    # innermost `{`. Queue entries still holding braces; collect finished ones.
    _gg_queue=("$_gg_lc")
    _gg_alts=()
    while [ "${#_gg_queue[@]}" -gt 0 ]; do
        _gg_s=${_gg_queue[${#_gg_queue[@]}-1]}
        unset "_gg_queue[${#_gg_queue[@]}-1]"
        case "$_gg_s" in
            *"$_gg_lb"*|*"$_gg_rb"*) ;;
            *) _gg_alts[${#_gg_alts[@]}]=$_gg_s; continue ;;
        esac
        _gg_pre=${_gg_s%%"$_gg_rb"*}
        _gg_head=${_gg_pre%"$_gg_lb"*}
        # No `}`, or no `{` before the first `}`: unbalanced, so block.
        if [ "$_gg_pre" = "$_gg_s" ] || [ "$_gg_head" = "$_gg_pre" ]; then printf 'env'; return 0; fi
        _gg_body=${_gg_pre##*"$_gg_lb"}
        _gg_tail=${_gg_s#*"$_gg_rb"}
        # Split by hand, not IFS, so an empty alternative (`{a,}`) survives.
        while :; do
            _gg_part=${_gg_body%%,*}
            _gg_queue[${#_gg_queue[@]}]=$_gg_head$_gg_part$_gg_tail
            [ "$_gg_part" = "$_gg_body" ] && break
            _gg_body=${_gg_body#*,}
        done
        if [ $(( ${#_gg_queue[@]} + ${#_gg_alts[@]} )) -gt 64 ]; then printf 'env'; return 0; fi
    done
    _gg_oldifs=$IFS
    IFS=$', \t\n\r\v\f'
    # set -f: the split must not glob a piece such as `*.md` against the working directory.
    set -f
    for _gg_a in "${_gg_alts[@]}"; do
        for _gg_p in $_gg_a; do
            case "$_gg_p" in '!'*) continue ;; esac
            _gg_r=$(classify_path "$_gg_p" glob)
            if [ -n "$_gg_r" ]; then IFS=$_gg_oldifs; set +f; printf '%s' "$_gg_r"; return 0; fi
            # Every candidate starts with `.`, so a piece with no `/` that
            # starts with any other literal character can't match one. A `\`
            # may be a separator on Windows, so such a piece never qualifies.
            case "$_gg_p" in
                */*|*'\'*|.*|$_gg_wc*) ;;
                *) continue ;;
            esac
            case "$_gg_p" in
                *$_gg_wc*)
                    _gg_suf=${_gg_p##*$_gg_wc}
                    case "$_gg_suf" in
                        */*) _gg_suf=${_gg_suf##*/}; _gg_exact=1 ;;
                        '') IFS=$_gg_oldifs; set +f; printf 'env'; return 0 ;;
                        *) _gg_exact=0 ;;
                    esac
                    ;;
                *) _gg_suf=${_gg_p##*/}; _gg_exact=1 ;;
            esac
            for _gg_cand in .env .envrc .env.local .env.development .env.production .env.staging .env.test \
                .env.development.local .env.production.local .env.staging.local .env.test.local .mcp.json \
                .env.bak .env.old .env.orig .env.backup .env.save .env.swp .env.tmp .env~ .env.copy \
                .env.prod .env.dev .env.stage .env.ci .env.preview .envrc~ .mcp.json~; do
                if [ "$_gg_exact" = 1 ]; then
                    [ "$_gg_cand" = "$_gg_suf" ] || continue
                else
                    case "$_gg_cand" in *"$_gg_suf") ;; *) continue ;; esac
                fi
                IFS=$_gg_oldifs; set +f
                case "$_gg_cand" in .mcp.json) printf 'mcp' ;; *) printf 'env' ;; esac
                return 0
            done
        done
    done
    IFS=$_gg_oldifs
    set +f
    return 0
}

TOOL_NAME=$(printf '%s' "$INPUT" | jq -r '.tool_name // empty' 2>/dev/null)

if [ "$TOOL_NAME" = "Grep" ]; then
    GREP_PATH=$(printf '%s' "$INPUT" | jq -r '.tool_input.path // empty' 2>/dev/null)
    GREP_GLOB=$(printf '%s' "$INPUT" | jq -r '.tool_input.glob // empty' 2>/dev/null)
    case "$(classify_path "$GREP_PATH")" in
        env) echo "BLOCKED: Grep path '$GREP_PATH' matches .env material — secrets must not be searched this way. (.env.example is the readable exception.)" >&2; exit 2 ;;
        mcp) echo "BLOCKED: Grep path '$GREP_PATH' matches .mcp.json — may hold inline MCP server secrets. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
    esac
    case "$(classify_grep_glob "$GREP_GLOB")" in
        env) echo "BLOCKED: Grep glob '$GREP_GLOB' matches .env material — secrets must not be searched this way. Narrow the glob (for example src/**/*.ts), use the path field, or omit the glob. (.env.example is the readable exception.)" >&2; exit 2 ;;
        mcp) echo "BLOCKED: Grep glob '$GREP_GLOB' matches .mcp.json — may hold inline MCP server secrets. Narrow the glob (for example src/**/*.ts), use the path field, or omit the glob. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
    esac
    exit 0
fi

if [ "$TOOL_NAME" = "Glob" ]; then
    GLOB_PATTERN=$(printf '%s' "$INPUT" | jq -r '.tool_input.pattern // empty' 2>/dev/null)
    GLOB_PATH=$(printf '%s' "$INPUT" | jq -r '.tool_input.path // empty' 2>/dev/null)
    case "$(classify_path "$GLOB_PATTERN" glob)" in
        env) echo "BLOCKED: Glob pattern '$GLOB_PATTERN' enumerates .env material. (.env.example is the readable exception.)" >&2; exit 2 ;;
        mcp) echo "BLOCKED: Glob pattern '$GLOB_PATTERN' enumerates .mcp.json. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
    esac
    case "$(classify_path "$GLOB_PATH")" in
        env) echo "BLOCKED: Glob path '$GLOB_PATH' enumerates .env material. (.env.example is the readable exception.)" >&2; exit 2 ;;
        mcp) echo "BLOCKED: Glob path '$GLOB_PATH' enumerates .mcp.json. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
    esac
    exit 0
fi

if [ "$TOOL_NAME" = "Bash" ]; then
    BASH_CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)
    _bc=$BASH_CMD
    while :; do
        case "$_bc" in
            [[:space:]]*) _bc=${_bc#?} ;;
            *[[:space:]]) _bc=${_bc%?} ;;
            *) break ;;
        esac
    done
    case "$_bc" in
        'cp .env.example .env'|'cp -n .env.example .env'|\
        'cp .mcp.json.example .mcp.json'|'cp -n .mcp.json.example .mcp.json'|\
        'test -e .env'|'test -f .env'|'[ -e .env ]'|'[ -f .env ]'|\
        'test -e .mcp.json'|'test -f .mcp.json'|'[ -e .mcp.json ]'|'[ -f .mcp.json ]'|\
        'git check-ignore .env'|'git check-ignore -v .env') exit 0 ;;
    esac
    case "$(classify_command "$BASH_CMD")" in
        env) echo "BLOCKED: Bash command references .env material — secrets must not be read this way. Allowed as-is: 'cp [-n] .env.example .env', 'test -e|-f .env', '[ -e|-f .env ]', 'git check-ignore [-v] .env'. (.env.example is the readable exception.)" >&2; exit 2 ;;
        mcp) echo "BLOCKED: Bash command references .mcp.json — may hold inline MCP server secrets. Allowed as-is: 'cp [-n] .mcp.json.example .mcp.json', 'test -e|-f .mcp.json', '[ -e|-f .mcp.json ]'. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
    esac
    exit 0
fi

# NotebookRead is not in every Claude Code version's tool list; kept so a
# version that has it is still covered.
if [ "$TOOL_NAME" = "NotebookRead" ]; then
    NB_PATH=$(printf '%s' "$INPUT" | jq -r '.tool_input.notebook_path // empty' 2>/dev/null)
    case "$(classify_path "$NB_PATH")" in
        env) echo "BLOCKED: NotebookRead path '$NB_PATH' targets .env material — secrets must not be read this way. (.env.example is the readable exception.)" >&2; exit 2 ;;
        mcp) echo "BLOCKED: NotebookRead path '$NB_PATH' targets .mcp.json — may hold inline MCP server secrets. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
    esac
    exit 0
fi

# Field names checked against context-mode 2.2.0. `path`, `file` and `url` name a
# file (`ctx_index` takes a file:// URL). `code`, `command` and every element of
# `commands[]` (`ctx_batch`) are command text. `ctx_index.content`,
# `ctx_index.source` and `queries` are inline text and labels, not file
# references, and stay unchecked.
case "$TOOL_NAME" in
    mcp__plugin_context-mode_*)
        for _field in path file url; do
            _val=$(printf '%s' "$INPUT" | jq -r --arg f "$_field" '.tool_input[$f]? // empty | strings' 2>/dev/null)
            case "$(classify_path "$_val")" in
                env) echo "BLOCKED: context-mode $_field '$_val' targets .env material — secrets must not be read this way. (.env.example is the readable exception.)" >&2; exit 2 ;;
                mcp) echo "BLOCKED: context-mode $_field '$_val' targets .mcp.json — may hold inline MCP server secrets. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
            esac
        done
        CTX_CMDS=$(printf '%s' "$INPUT" | jq -r '.tool_input.code?, .tool_input.command?, .tool_input.commands[]? | strings' 2>/dev/null)
        case "$(classify_command "$CTX_CMDS")" in
            env) echo "BLOCKED: context-mode code or command references .env material — secrets must not be read this way. (.env.example is the readable exception.)" >&2; exit 2 ;;
            mcp) echo "BLOCKED: context-mode code or command references .mcp.json — may hold inline MCP server secrets. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
        esac
        exit 0
        ;;
esac

[ "$TOOL_NAME" = "Read" ] || exit 0

FILE_PATH=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty' 2>/dev/null)
[ -n "$FILE_PATH" ] || exit 0

case "$(classify_path "$FILE_PATH")" in
    env) echo "BLOCKED: $FILE_PATH targets .env material — secrets must not be read this way. (.env.example is the readable exception.)" >&2; exit 2 ;;
    mcp) echo "BLOCKED: $FILE_PATH targets .mcp.json — may hold inline MCP server secrets. (.mcp.json.example is the readable exception.)" >&2; exit 2 ;;
esac

# `pages` is the Read tool's own bound for PDFs.
BOUNDED=$(printf '%s' "$INPUT" | jq -r '(.tool_input.offset // .tool_input.limit // .tool_input.pages) // empty' 2>/dev/null)
[ -n "$BOUNDED" ] && exit 0

# Media the Read tool renders natively (images visually, PDFs by page) →
# pass. No ${var,,} — macOS ships bash 3.2.
EXT=$(printf '%s' "${FILE_PATH##*.}" | tr '[:upper:]' '[:lower:]')
case "$EXT" in
    png|jpg|jpeg|gif|webp|pdf) exit 0 ;;
esac

if command -v cygpath >/dev/null 2>&1 && printf '%s' "$FILE_PATH" | grep -q '^[A-Za-z]:'; then
    FILE_PATH=$(cygpath -u "$FILE_PATH")
fi

[ -f "$FILE_PATH" ] && [ -r "$FILE_PATH" ] || exit 0

LINES=$(wc -l < "$FILE_PATH" 2>/dev/null | tr -d '[:space:]')
case "$LINES" in ''|*[!0-9]*) exit 0 ;; esac

if [ "$LINES" -gt "$LIMIT" ]; then
    echo "BLOCKED: $(basename "$FILE_PATH") is $LINES lines (unbounded-read limit $LIMIT). Re-read with offset/limit for the section you need, use Grep to locate it, or use ctx_execute with its file field to derive the answer in the sandbox." >&2
    exit 2
fi

exit 0
