#!/usr/bin/env bash
# Depth-1 backstop: inside a sub-agent, blocks dispatch (`Agent`, `Task`), the
# session tools (start, hand off), and shell commands that start an Orca
# session (`orca agent launch`, `orca worktree create ... --agent`,
# `orca claude-teams`) through `Bash` or context-mode's shell routes
# (`ctx_execute` with a shell language, `ctx_batch`).
# Every other tool, and every call from the main session, passes. hooks.md
# says `agent_id` identifies the subagent or in-process teammate the hook
# fires in. It is absent in the main session and in `--agent` sessions (not
# in docs; observed on macOS, Claude Code 2.1.346: an `--agent` main thread
# sends `agent_type` but no `agent_id`, and a sub-agent it spawns sends both).
# The tool-name check is exact, so near-names such as `TaskUpdate` pass
# whatever the settings.json matcher catches.
# Exit 2 blocks the call and feeds stderr back to the sub-agent.

INPUT=$(cat)
export LC_ALL=C

DISPATCH_MSG='Blocked: sub-agents do not dispatch other agents. Return a fan-out spec in your reply instead; the Orchestrator dispatches (Sub-Agent Architecture SOP § Constraint).'
SESSION_MSG='Blocked: sub-agents do not start, propose or hand off sessions. Say in your reply what session you think is needed and why; the Orchestrator decides with the user (Sub-Agent Architecture SOP § Constraint).'
CTX_EXEC=mcp__plugin_context-mode_context-mode__ctx_execute
CTX_BATCH=mcp__plugin_context-mode_context-mode__ctx_batch
MAX_CMD=8192

HAVE_JQ=false
command -v jq >/dev/null 2>&1 && HAVE_JQ=true

if $HAVE_JQ; then
    AGENT_ID=$(printf '%s' "$INPUT" | jq -r '.agent_id // empty' 2>/dev/null)
    [ -n "$AGENT_ID" ] || exit 0
    TOOL=$(printf '%s' "$INPUT" | jq -r '.tool_name // empty' 2>/dev/null)
else
    # No jq: match key/value shapes, not bare strings. A key must follow `{` or
    # `,`; a quote inside a JSON string value is always escaped (`\"`), so prompt
    # text that mentions "agent_id" or "tool_name" cannot match. Residual risk: a
    # nested `agent_id` key inside tool_input also matches. None of the guarded
    # tools takes one, and if one ever did the guard would block (fail closed),
    # which is the safer side for a depth backstop.
    AGENT_RE='[{,][[:space:]]*"agent_id"[[:space:]]*:[[:space:]]*"[^"]'
    [[ $INPUT =~ $AGENT_RE ]] || exit 0
    TOOL_RE='[{,][[:space:]]*"tool_name"[[:space:]]*:[[:space:]]*"([^"]*)"[[:space:]]*[,}]'
    [[ $INPUT =~ $TOOL_RE ]] || exit 0
    TOOL=${BASH_REMATCH[1]}
fi

case "$TOOL" in
    Agent|Task) echo "$DISPATCH_MSG" >&2; exit 2 ;;
    mcp__ccd_session__start_session|mcp__ccd_session__hand_off_to_session) echo "$SESSION_MSG" >&2; exit 2 ;;
    Bash|"$CTX_EXEC"|"$CTX_BATCH") ;;
    *) exit 0 ;;
esac

# --- Orca session starters in a shell command -------------------------------
# Only a command that runs orca counts: words inside quotes are text, so
# `rg "orca agent launch"` passes. Pure bash with no other programs, because
# the no-jq path runs with nothing but cat on PATH in the regression test.

# Cheap pre-filter on the raw input: no orca and no session-starter word
# means nothing to parse. Runs before any decoding.
case "$INPUT" in *[oO][rR][cC][aA]*) ;; *) exit 0 ;; esac
case "$INPUT" in *launch*|*claude-teams*|*worktree*) ;; *) exit 0 ;; esac
# Too long to parse quickly: block, since it names orca and a starter word.
if [ "${#INPUT}" -gt $((MAX_CMD * 2 + 4096)) ]; then
    echo "$SESSION_MSG" >&2; exit 2
fi

# decode_json <text>: <text> starts just after a JSON string's opening quote.
# Sets DEC to the decoded string and DEC_REST to the text after its closing
# quote.
decode_json() {
    local s=$1 i=0 n c
    n=${#s}
    DEC=''
    while [ "$i" -lt "$n" ]; do
        c=${s:i:1}
        if [ "$c" = '"' ]; then break; fi
        if [ "$c" = '\' ]; then
            i=$((i + 1)); c=${s:i:1}
            case "$c" in
                n) c=$'\n' ;;
                t) c=$'\t' ;;
                r) c='' ;;
                u) c='\u' ;;
            esac
        fi
        DEC+=$c
        i=$((i + 1))
    done
    DEC_REST=${s:i+1}
}

# json_string <key>: prints the decoded string value of <key> (no-jq path).
json_string() {
    local re="[{,][[:space:]]*\"$1\"[[:space:]]*:[[:space:]]*\"(.*)"
    [[ $INPUT =~ $re ]] || return 1
    decode_json "${BASH_REMATCH[1]}"
    printf '%s' "$DEC"
}

# json_string_array <key>: prints the strings of array <key>, one per line
# (no-jq path).
json_string_array() {
    local re="[{,][[:space:]]*\"$1\"[[:space:]]*:[[:space:]]*\\[(.*)"
    [[ $INPUT =~ $re ]] || return 1
    local s=${BASH_REMATCH[1]} out=''
    while :; do
        s=${s#"${s%%[![:space:],]*}"}
        [ "${s:0:1}" = '"' ] || break
        decode_json "${s:1}"
        out+=$DEC$'\n'
        s=$DEC_REST
    done
    printf '%s' "$out"
}

LANG_IN=''
if $HAVE_JQ; then
    case "$TOOL" in
        Bash) CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null) ;;
        "$CTX_EXEC")
            LANG_IN=$(printf '%s' "$INPUT" | jq -r '.tool_input.language // empty' 2>/dev/null)
            CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.code // empty' 2>/dev/null) ;;
        "$CTX_BATCH") CMD=$(printf '%s' "$INPUT" | jq -r '(.tool_input.commands // []) | join("\n")' 2>/dev/null) ;;
    esac
else
    case "$TOOL" in
        Bash) CMD=$(json_string command) ;;
        "$CTX_EXEC") LANG_IN=$(json_string language); CMD=$(json_string code) ;;
        "$CTX_BATCH") CMD=$(json_string_array commands) ;;
    esac
fi

# context-mode runs other languages too; only its shell routes are read.
if [ "$TOOL" = "$CTX_EXEC" ]; then
    case "$LANG_IN" in shell|bash|sh|zsh|dash|ksh|fish) ;; *) exit 0 ;; esac
fi

case "$CMD" in *[oO][rR][cC][aA]*) ;; *) exit 0 ;; esac
case "$CMD" in *launch*|*claude-teams*|*worktree*) ;; *) exit 0 ;; esac
if [ "${#CMD}" -gt "$MAX_CMD" ]; then
    echo "$SESSION_MSG" >&2; exit 2
fi

is_orca() {
    local w=$1 base
    case "$w" in
        '$ORCA_CLI_COMMAND'|'${ORCA_CLI_COMMAND}'|'${ORCA_CLI_COMMAND:-'*|'${ORCA_CLI_COMMAND-'*) return 0 ;;
    esac
    base=${w##*/}
    base=${base##*\\}
    case "$base" in orca|orca.exe|orca.cmd|orca-dev|orca-ide) return 0 ;; esac
    return 1
}

# check_segment: WORDS holds one simple command's words, quotes removed.
# Returns 1 when it starts an Orca session.
check_segment() {
    local k=0 n=${#WORDS[@]} w after_wrapper=false
    while [ "$k" -lt "$n" ]; do
        w=${WORDS[k]}
        if [[ $w =~ ^[A-Za-z_][A-Za-z0-9_]*= ]]; then k=$((k + 1)); continue; fi
        case "$w" in
            if|then|do|else|elif|while|until|'!'|'{'|'}') k=$((k + 1)); continue ;;
            env|command|exec|nohup|time|sudo) after_wrapper=true; k=$((k + 1)); continue ;;
            # timeout's duration comes before the command it runs.
            timeout|gtimeout) after_wrapper=true; k=$((k + 1))
                while [ "$k" -lt "$n" ] && [[ ${WORDS[k]} == -* ]]; do
                    case "${WORDS[k]}" in -k|-s|--kill-after|--signal) k=$((k + 1)) ;; esac
                    k=$((k + 1))
                done
                k=$((k + 1)); continue ;;
            -*) if $after_wrapper; then k=$((k + 1)); continue; fi ;;
        esac
        break
    done
    [ "$k" -lt "$n" ] || return 0
    is_orca "${WORDS[k]}" || return 0
    local j prev='' has_wt=false has_agent_flag=false
    for ((j = k + 1; j < n; j++)); do
        w=${WORDS[j]}
        [ "$prev" = agent ] && [ "$w" = launch ] && return 1
        [ "$w" = claude-teams ] && return 1
        [ "$prev" = worktree ] && [ "$w" = create ] && has_wt=true
        case "$w" in --agent|--agent=*) has_agent_flag=true ;; esac
        prev=$w
    done
    $has_wt && $has_agent_flag && return 1
    return 0
}

WORDS=()
WORD=''
INWORD=false
q=''
flush_word() { if $INWORD; then WORDS+=("$WORD"); fi; WORD=''; INWORD=false; }
end_segment() {
    flush_word
    if [ "${#WORDS[@]}" -gt 0 ]; then
        check_segment || { echo "$SESSION_MSG" >&2; exit 2; }
    fi
    WORDS=()
}

# A command substitution ($( ) or backticks) is its own command. The outer
# command's words, partial word and quote state are saved on a stack and put
# back when the substitution ends, so `--name "$(date)" --agent x` is still
# read as one command.
d=0
STK_KIND=(); STK_Q=(); STK_WORD=(); STK_WORDS=()
PDEPTH=(0)
SEP=$'\037'
push_sub() {
    local saved='' w
    for w in ${WORDS[@]+"${WORDS[@]}"}; do saved+=$w$SEP; done
    STK_KIND[d]=$1; STK_Q[d]=$q; STK_WORD[d]=$WORD; STK_WORDS[d]=$saved
    d=$((d + 1)); PDEPTH[d]=0
    WORDS=(); WORD=''; INWORD=false; q=''
}
pop_sub() {
    end_segment
    d=$((d - 1))
    q=${STK_Q[d]}
    WORD="${STK_WORD[d]}\$"; INWORD=true
    local s=${STK_WORDS[d]}
    WORDS=()
    while [ -n "$s" ]; do WORDS+=("${s%%"$SEP"*}"); s=${s#*"$SEP"}; done
}

i=0
n=${#CMD}
while [ "$i" -lt "$n" ]; do
    c=${CMD:i:1}
    nx=${CMD:i+1:1}
    if [ "$q" = "'" ]; then
        if [ "$c" = "'" ]; then q=''; else WORD+=$c; fi
    elif [ "$q" = '"' ]; then
        case "$c" in
            '"') q='' ;;
            '\') WORD+=$nx; i=$((i + 1)) ;;
            '`') push_sub '`' ;;
            '$') if [ "$nx" = '(' ]; then push_sub '('; i=$((i + 1)); else WORD+=$c; fi ;;
            *) WORD+=$c ;;
        esac
    else
        case "$c" in
            ' '|$'\t') flush_word ;;
            $'\n'|';'|'&'|'|') end_segment ;;
            '(') end_segment; PDEPTH[d]=$((PDEPTH[d] + 1)) ;;
            ')')
                if [ "${PDEPTH[d]}" -gt 0 ]; then PDEPTH[d]=$((PDEPTH[d] - 1)); end_segment
                elif [ "$d" -gt 0 ] && [ "${STK_KIND[d-1]}" = '(' ]; then pop_sub
                else end_segment; fi ;;
            '`')
                if [ "$d" -gt 0 ] && [ "${STK_KIND[d-1]}" = '`' ]; then pop_sub; else push_sub '`'; fi ;;
            '$') if [ "$nx" = '(' ]; then push_sub '('; i=$((i + 1)); else WORD+=$c; INWORD=true; fi ;;
            "'"|'"') q=$c; INWORD=true ;;
            '\') if [ "$nx" != $'\n' ]; then WORD+=$nx; INWORD=true; fi; i=$((i + 1)) ;;
            '#') if $INWORD; then WORD+=$c; else
                     while [ "$i" -lt "$n" ] && [ "${CMD:i:1}" != $'\n' ]; do i=$((i + 1)); done
                     continue
                 fi ;;
            *) WORD+=$c; INWORD=true ;;
        esac
    fi
    i=$((i + 1))
done
while [ "$d" -gt 0 ]; do pop_sub; done
end_segment

exit 0
