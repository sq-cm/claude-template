#!/usr/bin/env bash
# Exit 2 blocks the tool call and feeds stderr back to Claude as guidance.
# Bash checks names, wildcards, quote-split names, rg filter flags and recursive grep by scanning the whole command text; still a speed bump, not a wall (see Resources/Onboarding/SETUP.md).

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
    _classify_lc "$_p" "${2:-path}"
    printf '%s' "$_cl_r"
}

# classify_path without starting a process, for the Bash scan's per-word
# calls: $1 is already lowercase with `\` turned into `/`. Sets _cl_r.
_classify_lc() {
    _cl_r=
    _p=$1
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
    # Leave -f as the caller had it: the Bash scan calls this mid-split.
    case $- in *f*) _cl_nof=1 ;; *) _cl_nof=0; set -f ;; esac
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
            .env|.envrc|.envrc[.*_~-]*|.env[.*_~-]*)     _cl_r=env; break ;;
            .mcp.json|.mcp.json[.*~]*) _cl_r=mcp; break ;;
        esac
        if [ "$_mode" = "glob" ]; then
            case "$_c" in
                *.env|*.envrc|*.envrc[.*~]*|*.env[.*~]*) _cl_r=env; break ;;
                *.mcp.json|*.mcp.json[.*~]*) _cl_r=mcp; break ;;
            esac
        fi
    done
    IFS=$_oldifs
    [ "$_cl_nof" = 1 ] || set +f
    return 0
}

# Secrets file names a wildcard or glob is tested against. Lowercase.
GUARD_NAMES='.env .envrc .env.local .env.development .env.production .env.staging .env.test
    .env.development.local .env.production.local .env.staging.local .env.test.local .mcp.json
    .env.bak .env.old .env.orig .env.backup .env.save .env.swp .env.tmp .env~ .env.copy
    .env.prod .env.dev .env.stage .env.ci .env.preview .envrc~ .mcp.json~'

# Expand braces innermost-first into the array _eb_alts: the text before the
# first `}` holds the innermost `{`. Returns 1 when the braces are unbalanced
# and 2 when the expansion passes 64 alternatives.
expand_braces() {
    _eb_lb='{'
    _eb_rb='}'
    _eb_queue=("$1")
    _eb_alts=()
    while [ "${#_eb_queue[@]}" -gt 0 ]; do
        _eb_s=${_eb_queue[${#_eb_queue[@]}-1]}
        unset "_eb_queue[${#_eb_queue[@]}-1]"
        case "$_eb_s" in
            *"$_eb_lb"*|*"$_eb_rb"*) ;;
            *) _eb_alts[${#_eb_alts[@]}]=$_eb_s; continue ;;
        esac
        _eb_pre=${_eb_s%%"$_eb_rb"*}
        _eb_head=${_eb_pre%"$_eb_lb"*}
        # No `}`, or no `{` before the first `}`: unbalanced.
        if [ "$_eb_pre" = "$_eb_s" ] || [ "$_eb_head" = "$_eb_pre" ]; then return 1; fi
        _eb_body=${_eb_pre##*"$_eb_lb"}
        _eb_tail=${_eb_s#*"$_eb_rb"}
        # Split by hand, not IFS, so an empty alternative (`{a,}`) survives.
        while :; do
            _eb_part=${_eb_body%%,*}
            _eb_queue[${#_eb_queue[@]}]=$_eb_head$_eb_part$_eb_tail
            [ "$_eb_part" = "$_eb_body" ] && break
            _eb_body=${_eb_body#*,}
        done
        if [ $(( ${#_eb_queue[@]} + ${#_eb_alts[@]} )) -gt 64 ]; then return 2; fi
    done
    return 0
}

# --- Bash scan --------------------------------------------------------------
# One pass over the whole command text that ignores quoting and shell
# structure, so loops, $( ), heredocs, comments and `bash -c` strings are all
# read. Quote characters are deleted first, so text that only mentions a dot
# wildcard or recursive grep (a commit message, an echo) blocks too; the block
# messages say how to rephrase. Whole-text edits run once through sed and tr,
# because bash 3.2's ${var//} is quadratic; every per-word step is a shell
# builtin on a word of at most 1,024 characters, and the command is capped at
# 64 KB, so a long command can't time the hook out (a timeout lets the call
# through). classify_grep_glob is the one helper that starts processes, and
# it runs at most 16 times per command.

_SC_WS=$' \t\n\v\f'
_BS='\'

# $1 is a prefix of $2 at least $3 characters long (GNU grep accepts
# unambiguous long-option and argument prefixes).
_cc_pfx() {
    [ "${#1}" -ge "$3" ] || return 1
    case "$2" in "$1"*) return 0 ;; esac
    return 1
}

# How many times the character $2 occurs in $1, by field splitting (linear,
# unlike ${var//}). Needs set -f. Sets _ct.
_cc_count() {
    _ct=0
    case "$1" in *"$2"*) ;; *) return 0 ;; esac
    _ct_oldifs=$IFS; IFS=$2
    for _ct_x in x$1x; do _ct=$((_ct + 1)); done
    IFS=$_ct_oldifs
    _ct=$((_ct - 1))
}

# A pattern piece with no `(`, `)` or `|`, inside one path segment. It can
# reach a secrets file only when it starts with `.` (a wildcard never matches
# a leading dot). Sets _cc_hit=glob.
_cc_piece() {
    case "$1" in .*[*?[^#]*) ;; *) return 0 ;; esac
    # Lowercasing changes what a range or a negated class matches, a nested
    # `[` may be a POSIX class, and zsh's extendedglob reads `^` and `#`.
    case "$1" in
        *'['*'-'*|*'[!'*|*'[^'*|*'[['*|*[\^#]*) _cc_hit=glob; return 0 ;;
    esac
    # Many wildcards could make the matcher backtrack for long.
    _cc_count "$1" '*'
    if [ "$_ct" -gt 8 ]; then _cc_hit=glob; return 0; fi
    IFS=$_SC_WS
    for _pc_n in $GUARD_NAMES; do
        case "$_pc_n" in $1) _cc_hit=glob; return 0 ;; esac
    done
}

# One path segment. Parens left over from `$( )` or `( )` around the word are
# trimmed; any that remain are zsh or ksh groups (`.e(n|x)v`, `.@(env)`) or a
# zsh glob qualifier (`*(D)`), tested as extended patterns. Sets _cc_hit=glob.
_cc_seg() {
    _sg=$1
    _cc_count "$_sg" '('; _sg_o=$_ct
    _cc_count "$_sg" ')'; _sg_c=$_ct
    while [ "$_sg_c" -gt "$_sg_o" ]; do
        case "$_sg" in *')') _sg=${_sg%?}; _sg_c=$((_sg_c - 1)) ;; *) break ;; esac
    done
    while [ "$_sg_o" -gt "$_sg_c" ]; do
        case "$_sg" in '('*) _sg=${_sg#?}; _sg_o=$((_sg_o - 1)) ;; *) break ;; esac
    done
    case "$_sg" in
        *'('*|*')'*) ;;
        *)
            _sg_oldifs=$IFS; IFS='|'
            for _sg_p in $_sg; do
                _cc_piece "$_sg_p"
                [ -n "$_cc_hit" ] && break
            done
            IFS=$_sg_oldifs
            return 0
            ;;
    esac
    if [ "$_sg_o" != "$_sg_c" ]; then
        # Not a group the shell would glob (zsh rejects `/` inside one, so a
        # `/` split leaves require(./x) like this): test the pieces between.
        _sg_oldifs=$IFS; IFS='()|'
        for _sg_p in $_sg; do
            _cc_piece "$_sg_p"
            [ -n "$_cc_hit" ] && break
        done
        IFS=$_sg_oldifs
        return 0
    fi
    # Before bash 5.2, extglob's !( ) also matches dotfiles. Deep nesting
    # could make the matcher below slow, so it blocks instead.
    case "$_sg" in '!('*) _cc_hit=glob; return 0 ;; esac
    _cc_count "$_sg" '*'
    if [ "$_sg_o" -gt 8 ] || [ "$_ct" -gt 8 ]; then _cc_hit=glob; return 0; fi
    # A trailing group may be a zsh glob qualifier: (D) adds dotfiles to any
    # wildcard, and the pattern before it is tested on its own.
    case "$_sg" in
        ?*'('*')')
            _sg_x='('
            _sg_q=${_sg##*"$_sg_x"}; _sg_pre=${_sg%"$_sg_x"*}
            case "$_sg_q" in
                *d*')') case "$_sg_pre" in *[*?[]*) _cc_hit=glob; return 0 ;; esac ;;
            esac
            case "$_sg_pre" in *'('*|*')'*) ;; *) _cc_piece "$_sg_pre"; [ -n "$_cc_hit" ] && return 0 ;; esac
            ;;
    esac
    _sg_x='('
    _sg_x="@(${_sg//"$_sg_x"/@(})"
    _sg_x=${_sg_x//@@\(/@(}; _sg_x=${_sg_x//\*@\(/*(}; _sg_x=${_sg_x//\?@\(/?(}
    _sg_x=${_sg_x//+@\(/+(}; _sg_x=${_sg_x//!@\(/!(}
    IFS=$_SC_WS
    for _sg_n in $GUARD_NAMES; do
        case "$_sg_n" in $_sg_x) _cc_hit=glob; return 0 ;; esac
    done
}

# Wildcard checks on one whitespace-separated word: $1 still holds its
# backslashes, $2 has them removed. Sets _cc_hit=glob.
_cc_word() {
    # A backslash inside a dot segment changes what the shell reads there
    # (.e\?v, or .e\nv inside $'..'), so it blocks.
    case "$1" in
        *"$_BS"*)
            IFS='/;&<>`$=:|(){}'
            for _wd_s in $1; do
                while :; do case "$_wd_s" in "$_BS"*) _wd_s=${_wd_s#?} ;; *) break ;; esac; done
                case "$_wd_s" in .*"$_BS"*) _cc_hit=glob; break ;; esac
            done
            IFS=$_SC_WS
            [ -n "$_cc_hit" ] && return 0
            ;;
    esac
    _wd_w=$2
    # A variable, $( ) or backtick can stand for any text, a `/` included, so
    # each becomes `*/`: .e${x}nv reads .e*/nv, whose first segment is .e*.
    case "$_wd_w" in
        *'$'*|*'`'*)
            _wd_r=$_wd_w; _wd_w=
            while :; do
                case "$_wd_r" in *'$'*|*'`'*) ;; *) break ;; esac
                _wd_h=${_wd_r%%[\$\`]*}; _wd_r=${_wd_r#"$_wd_h"}
                _wd_w=$_wd_w$_wd_h
                case "$_wd_r" in
                    '`'*) _wd_r=${_wd_r#?}; _wd_w="$_wd_w*/" ;;
                    '$('*) _wd_r=${_wd_r#??}; _wd_w="$_wd_w*/" ;;
                    '${'*'}'*) _wd_r=${_wd_r#*\}}; _wd_w="$_wd_w*/" ;;
                    '$'[0-9@*#?!-]*) _wd_r=${_wd_r#??}; _wd_w="$_wd_w*/" ;;
                    '$'[a-z_]*)
                        _wd_r=${_wd_r#?}
                        while :; do case "$_wd_r" in [a-z0-9_]*) _wd_r=${_wd_r#?} ;; *) break ;; esac; done
                        _wd_w="$_wd_w*/" ;;
                    *) _wd_r=${_wd_r#?} ;;
                esac
            done
            _wd_w=$_wd_w$_wd_r
            ;;
    esac
    case "$_wd_w" in *.*) ;; *'('*) case "$_wd_w" in *[*?[]*|*'!('*) ;; *) return 0 ;; esac ;; *) return 0 ;; esac
    IFS=';&<>=:'
    for _wd_p in $_wd_w; do
        IFS=$_SC_WS
        case "$_wd_p" in *.*|*'('*) ;; *) continue ;; esac
        case "$_wd_p" in
            *'{'*|*'}'*)
                # A class can hide a brace from the expander.
                case "$_wd_p" in *'['*) _cc_hit=glob; return 0 ;; esac
                expand_braces "$_wd_p"
                case $? in
                    0) ;;
                    # Unbalanced braces are literal to the shell.
                    1) _eb_alts=("${_wd_p//[\{\}]/}") ;;
                    *) _cc_hit=glob; return 0 ;;
                esac
                # A sequence ({m..o}) yields letters or digits: also test
                # the word with `*` standing in for its braces.
                case "$_wd_p" in
                    *'{'*..*'}'*) _eb_alts[${#_eb_alts[@]}]=${_wd_p//\{*\}/*} ;;
                esac
                ;;
            *) _eb_alts=("$_wd_p") ;;
        esac
        for _wd_a in "${_eb_alts[@]}"; do
            # An expanded alternative may spell a name out: .{e,x}nv.
            if [ "$_wd_a" != "$_wd_p" ]; then
                _classify_lc "$_wd_a"
                [ -n "$_cl_r" ] && { _cc_hit=glob; return 0; }
            fi
            IFS='/'
            for _wd_s in $_wd_a; do
                IFS=$_SC_WS
                _cc_seg "$_wd_s"
                [ -n "$_cc_hit" ] && return 0
            done
            IFS=$_SC_WS
        done
        IFS=';&<>=:'
    done
    IFS=$_SC_WS
}

# grep and rg state. A recursive flag counts anywhere after a grep-family
# word, so a later `sort -r` or `rm -rf` counts too. Each grep-family word
# opens a context, and an --include counts for it only before the next
# ; & | ( ) ` or newline, quoted or not.
_cc_reset() {
    _gs_grep=0; _gs_rec=0; _gs_inc=0; _gs_bad=0; _gs_cut=0; _gs_pend=
    _gs_rg=0; _gs_u=0; _gs_hid=0; _gs_noig=0
}

# A --include or rg glob value; $1 = inc or glob. Empty values, and any past
# the 16th in a command, fail.
_cc_val() {
    _cc_ng=$((_cc_ng + 1))
    if [ -z "$2" ] || [ "$_cc_ng" -gt 16 ] || [ -n "$(classify_grep_glob "$2")" ]; then
        case "$1" in inc) _gs_bad=1 ;; *) _cc_hit=rg ;; esac
    fi
}

# Close the current grep context.
_cc_grepend() {
    [ "$_gs_pend" = inc ] && { _gs_bad=1; _gs_pend=; }
    if [ "$_gs_rec" = 1 ] && { [ "$_gs_inc" = 0 ] || [ "$_gs_bad" = 1 ]; }; then _cc_hit=grep; fi
    _gs_rec=0; _gs_inc=0; _gs_bad=0; _gs_cut=0
}

# Recursive flags after a grep-family word, with no option parsing: -r counts
# even after `--` or as a pattern.
_cc_grepflag() {
    case "$1" in
        --*)
            _gf_n=${1%%=*}
            case "$1" in *=*) _gf_v=${1#*=}; _gf_has=1 ;; *) _gf_v=; _gf_has=0 ;; esac
            if _cc_pfx "$_gf_n" --recursive 5 || _cc_pfx "$_gf_n" --dereference-recursive 5; then
                _gs_rec=1
            elif _cc_pfx "$_gf_n" --directories 4; then
                [ "$_gf_has" = 1 ] && _cc_pfx "$_gf_v" recurse 3 && _gs_rec=1
            elif _cc_pfx "$_gf_n" --include 5; then
                if [ "$_gs_cut" = 1 ]; then :
                elif [ "$_gf_has" = 1 ]; then _gs_inc=1; _cc_val inc "$_gf_v"
                else _gs_inc=1; _gs_pend=inc
                fi
            fi
            # git grep: --no-index searches outside the repo's tracked files,
            # and --no-exclude-standard drops .gitignore.
            case "$_gf_n" in --no-ind*|--no-exc*) _gs_rec=1 ;; esac
            ;;
        -?*) case "$1" in *r*) _gs_rec=1 ;; esac ;;
        *) _cc_pfx "$1" recurse 3 && _gs_rec=1 ;;
    esac
}

# rg flags that drop its gitignore and hidden-file filters, counted anywhere
# after an rg word.
_cc_rgflag() {
    case "$1" in
        --glob|--iglob) _gs_pend=glob ;;
        --glob=*|--iglob=*) _cc_val glob "${1#*=}" ;;
        --hidden) _gs_hid=1 ;;
        --unrestricted) _gs_u=$((_gs_u + 1)) ;;
        --no-ignore*) _gs_noig=1 ;;
        --*) ;;
        -?*)
            _rf_f=$1
            case "$1" in
                *g*)
                    # -g takes the rest of the bundle (an `=` is dropped) or the next word.
                    _rf_f=${1%%g*}; _rf_v=${1#*g}; _rf_v=${_rf_v#=}
                    if [ -n "$_rf_v" ]; then _cc_val glob "$_rf_v"; else _gs_pend=glob; fi
                    ;;
            esac
            _cc_count "$_rf_f" u
            _gs_u=$((_gs_u + _ct))
            case "$_rf_f" in *.*) _gs_hid=1 ;; esac
            ;;
    esac
}

# One word, split off at ; & | ( ) ` $ < >; `;` marks a cut.
_cc_flag() {
    if [ "$1" = ';' ]; then
        _gs_cut=1
        case "$_gs_pend" in inc) _gs_bad=1 ;; glob) _cc_hit=rg ;; esac
        _gs_pend=
        return 0
    fi
    if [ -n "$_gs_pend" ]; then
        _cc_val "$_gs_pend" "$1"; _gs_pend=
        return 0
    fi
    case "$1" in
        -*) ;;
        *)
            _fl_b=${1##*/}; _fl_b=${_fl_b#=}
            _fl_k=
            case "$_fl_b" in
                rgrep) _fl_k=rgrep ;;
                *grep|ug) _fl_k=grep ;;
                rg|rg.exe) _fl_k=rg ;;
                # A wildcard command word such as gre? or r?.
                *[!*?]*)
                    case "$_fl_b" in
                        *[*?[]*)
                            case rgrep in $_fl_b) _fl_k=rgrep ;; esac
                            [ -n "$_fl_k" ] || case grep in $_fl_b) _fl_k=grep ;; esac
                            [ -n "$_fl_k" ] || case rg in $_fl_b) _fl_k=rg ;; esac
                            ;;
                    esac
                    ;;
            esac
            case "$_fl_k" in
                grep|rgrep)
                    [ "$_gs_grep" = 1 ] && _cc_grepend
                    _gs_grep=1
                    [ "$_fl_k" = rgrep ] && _gs_rec=1
                    return 0 ;;
                rg) _gs_rg=1; return 0 ;;
            esac
            ;;
    esac
    [ "$_gs_grep" = 1 ] && _cc_grepflag "$1"
    [ "$_gs_rg" = 1 ] && _cc_rgflag "$1"
    return 0
}

# One word for the grep and rg checks, split at ; & | ( ) ` (each a cut) and
# at $ < >.
_cc_flags() {
    case "$1" in
        *[\;\&\|\(\)\`\$\<\>]*) ;;
        *) _cc_flag "$1"; return 0 ;;
    esac
    _fs_w=$1
    _fs_i=0
    IFS=';&|()`'
    for _fs_p in $_fs_w; do
        [ "$_fs_i" = 0 ] || _cc_flag ';'
        _fs_i=1
        IFS='$<>'
        for _fs_q in $_fs_p; do
            [ -n "$_fs_q" ] && _cc_flag "$_fs_q"
            [ -n "$_cc_hit" ] && break
        done
        IFS=';&|()`'
        [ -n "$_cc_hit" ] && break
    done
    IFS=$_SC_WS
    # Field splitting drops a trailing delimiter, so add its cut here.
    case "$_fs_w" in *[\;\&\|\(\)\`]) _cc_flag ';' ;; esac
}

# $1 is the lowercased command. Sets _cc_hit, and _sc_n (the text with quote
# characters and backslashes removed) for the name check.
_cc_scan() {
    # $'\x2e' and $'\056' can spell any character, the dot included.
    case "$1" in
        *"\$'"*) case "$1" in *"$_BS"[xuc0-7]*) _cc_hit=escape; return 0 ;; esac ;;
    esac
    # Join continued lines ($!N: BSD sed's N on the last line quits without
    # printing); $'..' and $".." quote too, and $'' is empty, so
    # .e$''nv reads .env; delete quote characters; a newline cuts like `;`.
    _sc_t=$(printf '%s\n' "$1" | sed -e ':a' -e '/\\$/{' -e '$!N' -e 's/\\\n//' -e 'ta' -e '}' -e "s/\\\$\\(['\"]\\)/\\1/g" | tr -d "'\"" | tr '\n\r' '; ')
    # Fail closed: the pipeline always prints the final newline's `;`.
    if [ -z "$_sc_t" ]; then _cc_hit=env; return 0; fi
    _sc_n=$(printf '%s' "$_sc_t" | tr -d '\\')
    # zsh ignores underscores in option names (GLOB_DOTS).
    case "$(printf '%s' "$_sc_n" | tr -d '_')" in
        *--no-ignore-files*|*grepoptions*) _cc_hit=shim; return 0 ;;
        *dotglob*|*globdots*|*globignore*) _cc_hit=dotglob; return 0 ;;
    esac
    shopt -s extglob
    _sc_oldifs=$IFS
    IFS=$_SC_WS
    set -f
    _cc_ng=0
    _cc_reset
    for _sc_w in $_sc_t; do
        if [ "${#_sc_w}" -gt 1024 ]; then
            case "$_sc_w" in *[.\(\)\{\}\$\`\\\;\&\|\<\>\*\?\[]*) _cc_hit=long; break ;; esac
        fi
        case "$_sc_w" in *"$_BS"*) _sc_w2=${_sc_w//"$_BS"/} ;; *) _sc_w2=$_sc_w ;; esac
        case "$_sc_w2" in *.*|*'('*) _cc_word "$_sc_w" "$_sc_w2" ;; esac
        [ -n "$_cc_hit" ] && break
        _cc_flags "$_sc_w2"
        [ -n "$_cc_hit" ] && break
    done
    if [ -z "$_cc_hit" ]; then
        [ "$_gs_pend" = glob ] && _cc_hit=rg
        [ "$_gs_grep" = 1 ] && _cc_grepend
        if [ "$_gs_u" -ge 2 ] || { { [ "$_gs_u" -ge 1 ] || [ "$_gs_noig" = 1 ]; } && [ "$_gs_hid" = 1 ]; }; then
            _cc_hit=rg
        fi
    fi
    IFS=$_sc_oldifs
    set +f
}

# Name check: does any word name a secrets file? $1 is lowercase. $2 = shell
# also tests a joined short flag's remainder (-f.env). Sets _cc_hit.
_cc_names() {
    case "$1" in
        *.env*|*.mcp.json*) ;;
        *) return 0 ;;
    esac
    _cc_words=$(printf '%s' "$1" | tr ';|&<>(){}$=,@:"`'"'" ' ' | tr '\\' '/')
    _cc_oldifs=$IFS
    IFS=$' \t\n'
    # set -f: the split must not glob `*.env` against the working directory.
    set -f
    for _cc_t in $_cc_words; do
        case "$_cc_t" in *.env*|*.mcp.json*) ;; *) continue ;; esac
        # Fail closed on a word too long to trim quickly.
        if [ "${#_cc_t}" -gt 1024 ]; then
            case "$_cc_t" in *.mcp.json*) _cc_hit=mcp ;; *) _cc_hit=env ;; esac
            break
        fi
        _classify_lc "$_cc_t"
        case "$_cc_t" in
            *[*?]*.env*|*[*?]*.mcp.json*) [ -n "$_cl_r" ] || _classify_lc "$_cc_t" glob ;;
        esac
        if [ -z "$_cl_r" ] && [ "${2:-}" = shell ]; then
            case "$_cc_t" in
                --*) ;;
                -?*)
                    _cc_b=${_cc_t#-}
                    while :; do case "$_cc_b" in [a-z0-9]*) _cc_b=${_cc_b#?} ;; *) break ;; esac; done
                    _classify_lc "$_cc_b"
                    ;;
            esac
        fi
        if [ -n "$_cl_r" ]; then _cc_hit=$_cl_r; break; fi
    done
    IFS=$_cc_oldifs
    set +f
    return 0
}

# $2 = shell turns on the Bash scan. Context-mode code is Python or JS as
# often as shell, so it stays name-only.
classify_command() {
    _cc_lc=$(printf '%s' "${1:-}" | tr '[:upper:]' '[:lower:]')
    # Fail closed, as in classify_path: an empty tr result means tr failed.
    if [ -n "${1:-}" ] && [ -z "$_cc_lc" ]; then printf 'env'; return 0; fi
    _cc_hit=
    _cc_names "$_cc_lc" "${2:-}"
    if [ -z "$_cc_hit" ] && [ "${2:-}" = shell ]; then
        if [ "${#_cc_lc}" -gt 65536 ]; then printf 'long'; return 0; fi
        _cc_scan "$_cc_lc"
        [ -n "$_cc_hit" ] || _cc_names "$_sc_n" shell
    fi
    printf '%s' "$_cc_hit"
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
    expand_braces "$_gg_lc" || { printf 'env'; return 0; }
    _gg_alts=("${_eb_alts[@]}")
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
            for _gg_cand in $GUARD_NAMES; do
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
    # The allowed commands below are short; skip the trim on long input.
    [ "${#_bc}" -lt 128 ] || _bc=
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
    case "$(classify_command "$BASH_CMD" shell)" in
        grep) echo "BLOCKED: recursive grep can read secrets files it never names. Use rg (it skips gitignored files), or give the grep its own Bash call with --include and a narrow pattern such as --include='*.md' placed before any ; & | ( or \$( . A -r anywhere after grep counts, so a later sort -r or rm -rf needs its own Bash call too. This check reads the whole command text, quotes, comments and heredocs included. If the text is only a message or a pattern, write it to a file with the Write tool and pass the file (git commit -F msg.txt, grep -f patterns.txt)." >&2; exit 2 ;;
        rg) echo "BLOCKED: these rg flags let it read gitignored or hidden files, which can include .env or .mcp.json. Drop -uu, or -u/--no-ignore together with --hidden, and keep -g/--glob narrow (for example -g '*.md'). This check reads the whole command text, quotes, comments and heredocs included. If the text is only a message or a pattern, write it to a file with the Write tool and pass the file (git commit -F msg.txt, grep -f patterns.txt)." >&2; exit 2 ;;
        glob) echo "BLOCKED: a dot wildcard in this command (such as .* or .e?v) could match .env or .mcp.json. Name the files you mean, or use a pattern that does not start with a dot (ls -a lists dotfiles). This check reads the whole command text, quotes, comments and heredocs included. If the text is only a message or a pattern, write it to a file with the Write tool and pass the file (git commit -F msg.txt, grep -f patterns.txt)." >&2; exit 2 ;;
        shim) echo "BLOCKED: --no-ignore-files and GREP_OPTIONS make grep search gitignored files, which include .env and .mcp.json. Drop them and search with rg, or name the files you mean. This check reads the whole command text, quotes, comments and heredocs included. If the text is only a message or a pattern, write it to a file with the Write tool and pass the file (git commit -F msg.txt, grep -f patterns.txt)." >&2; exit 2 ;;
        dotglob) echo "BLOCKED: dotglob, globdots and GLOBIGNORE make a plain * match dotfiles, which include .env and .mcp.json. Drop the option and name the files you mean. This check reads the whole command text, quotes, comments and heredocs included. If the text is only a message or a pattern, write it to a file with the Write tool and pass the file (git commit -F msg.txt, grep -f patterns.txt)." >&2; exit 2 ;;
        escape) echo "BLOCKED: an ANSI-C escape such as \$'\x2e' or \$'\056' can spell .env or .mcp.json. Write the characters out instead of escaping them. This check reads the whole command text, quotes, comments and heredocs included. If the text is only a message or a pattern, write it to a file with the Write tool and pass the file (git commit -F msg.txt, grep -f patterns.txt)." >&2; exit 2 ;;
        long) echo "BLOCKED: this command is too long to check quickly (over 64 KB, or one word over 1,024 characters that holds special characters). Write long content with the Write tool and pass the file (for example curl -d @body.json), or split the command." >&2; exit 2 ;;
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
