#!/usr/bin/env bash
# MUST always exit 0: only exit 0 is success; any other code is a hook error
# (the session still starts; code.claude.com/docs/en/hooks.md).

set -u

# Install rows record the project path in Claude Code's own form, so keep the
# unconverted value for comparing against them.
PROJECT_PATH="${CLAUDE_PROJECT_DIR:-$(pwd)}"
DIR="${CLAUDE_PROJECT_DIR:-.}"
if command -v cygpath >/dev/null 2>&1; then
  DIR=$(cygpath -u "$DIR" 2>/dev/null || echo "$DIR")
fi

MIGRATE_NOTICE=""

emit_silent() {
  if [ -n "$MIGRATE_NOTICE" ] && command -v jq >/dev/null 2>&1; then
    jq -n --arg m "$MIGRATE_NOTICE" '{systemMessage: $m}' 2>/dev/null
  fi
  exit 0
}

emit_context() {
  # `local enc=$(...)` would mask the pipeline's exit status behind the
  # always-successful `local` assignment. Declare, assign and capture the
  # status as separate statements.
  local enc
  local rc
  enc="$(printf '%s' "$1" | jq -Rs .)"
  rc=$?
  if [ "$rc" -ne 0 ] || [ -z "$enc" ]; then
    log_error "jq present, encoding failed (exit $rc) — onboarding context skipped"
    emit_silent
  fi
  if [ -n "$MIGRATE_NOTICE" ]; then
    local msg
    msg="$(printf '%s' "$MIGRATE_NOTICE" | jq -Rs .)" || msg='""'
    printf '{"systemMessage":%s,"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' "$msg" "$enc"
  else
    printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":%s}}\n' "$enc"
  fi
  exit 0
}

log_error() {
  mkdir -p "$DIR/Vault/Memory" 2>/dev/null || true
  printf '%s — %s\n' "$(date -u +%FT%TZ 2>/dev/null || echo '?')" "$1" \
    >> "$DIR/Vault/Memory/onboarding-errors.md" 2>/dev/null || true
}

# Windows jq ends each output line with CRLF. This strips that one CR, keeps any
# CR inside a value, and returns jq's exit status.
jq_lines() ( set -o pipefail; jq -r "$@" | LC_ALL=C sed $'s/\r$//' )

# Google Drive for desktop drops POSIX mode bits on any file it downloads
# from another device (not in Google's docs; observed in this vault), so git
# skips a hook that lands as -rw------- with "hook was ignored".
TIER1_HOOKS="absent"
if [ -f "$DIR/AGENTS.md" ] && [ -d "$DIR/.githooks" ]; then
  for h in "$DIR/.githooks/pre-commit" "$DIR/.githooks/pre-push"; do
    [ -f "$h" ] || continue
    [ "$TIER1_HOOKS" = "absent" ] && TIER1_HOOKS="ok"
    [ -x "$h" ] && continue
    chmod +x "$h" 2>/dev/null || true
    if [ -x "$h" ]; then
      [ "$TIER1_HOOKS" = "ok" ] && TIER1_HOOKS="restored"
    else
      TIER1_HOOKS="not-restored"
    fi
  done
fi

if [ "${CLAUDE_TEMPLATE_MAINTAINER:-}" = "1" ]; then emit_silent; fi

if [ ! -f "$DIR/AGENTS.md" ] || [ ! -d "$DIR/.claude/agents" ]; then emit_silent; fi

# The .git directory test comes first because rev-parse also succeeds when
# DIR sits inside some enclosing repository.
if [ -d "$DIR/.git" ] \
   && git -C "$DIR" rev-parse --git-dir >/dev/null 2>&1 \
   && [ "$(git -C "$DIR" remote get-url --push origin 2>/dev/null || echo "")" = "no_push" ] \
   && git -C "$DIR" rev-parse --verify --quiet refs/heads/main >/dev/null 2>&1 \
   && ! git -C "$DIR" rev-parse --verify --quiet refs/heads/local/main >/dev/null 2>&1; then
  LM_GITDIR="$(git -C "$DIR" rev-parse --absolute-git-dir 2>/dev/null || echo "")"
  if [ -n "$LM_GITDIR" ] && [ ! -d "$LM_GITDIR/rebase-merge" ] && [ ! -d "$LM_GITDIR/rebase-apply" ] && [ ! -f "$LM_GITDIR/MERGE_HEAD" ]; then
    if [ "$(git -C "$DIR" symbolic-ref --quiet --short HEAD 2>/dev/null || echo "")" = "main" ]; then
      git -C "$DIR" checkout -b local/main >/dev/null 2>&1 \
        || log_error "could not create and switch to local/main — run: git checkout -b local/main"
    else
      git -C "$DIR" branch local/main main >/dev/null 2>&1 \
        || log_error "could not create local/main — run: git branch local/main main"
    fi
  fi
fi

MIGRATE_STATE="$DIR/Vault/Memory/.notes-migration-state"
# A linked or dangling Notes/ still reaches the script, which refuses it.
if { [ -d "$DIR/Notes" ] || [ -L "$DIR/Notes" ]; } && [ -f "$DIR/Vault/Scripts/migrate-notes-to-inbox.sh" ]; then
  MIGRATE_OUT="$(bash "$DIR/Vault/Scripts/migrate-notes-to-inbox.sh" --hook 2>&1)"
  if [ -d "$DIR/Notes" ] || [ -L "$DIR/Notes" ]; then
    MIGRATE_SIG="$(printf '%s\n' "$MIGRATE_OUT" | grep -v 'moved [0-9]* item' | cksum | awk '{print $1}')"
    if [ "$(cat "$MIGRATE_STATE" 2>/dev/null)" != "$MIGRATE_SIG" ]; then
      log_error "Notes/ -> Inbox/ migration incomplete: $MIGRATE_OUT"
      mkdir -p "$DIR/Vault/Memory" 2>/dev/null || true
      printf '%s\n' "$MIGRATE_SIG" > "$MIGRATE_STATE" 2>/dev/null || true
      case "$MIGRATE_OUT" in
        *"Inbox: skipped, nothing moved."*)
          MIGRATE_LINKS="$(printf '%s\n' "$MIGRATE_OUT" | sed -n 's/^  link: //p' | tr '\n' ' ')"
          MIGRATE_NOTICE="Notes/ wasn't moved to Inbox/ because a folder is a link to another folder: ${MIGRATE_LINKS% }. Move its contents by hand, or remove the link, then run: bash Vault/Scripts/migrate-notes-to-inbox.sh" ;;
        *"Inbox: not started. Git could not check"*) MIGRATE_NOTICE="Notes/ wasn't moved to Inbox/ because Git couldn't check it for tracked files. Make sure Git works in this folder, then run: bash Vault/Scripts/migrate-notes-to-inbox.sh" ;;
        *"skipped."*) MIGRATE_NOTICE="Notes/ wasn't moved to Inbox/ because git still tracks files in it. Run /update, then: bash Vault/Scripts/migrate-notes-to-inbox.sh" ;;
        *) MIGRATE_NOTICE="Some files in Notes/ couldn't move to Inbox/ because the same names already exist there. Sort them out, then run: bash Vault/Scripts/migrate-notes-to-inbox.sh" ;;
      esac
    fi
  fi
fi
[ -d "$DIR/Notes" ] || [ -L "$DIR/Notes" ] || rm -f "$MIGRATE_STATE" 2>/dev/null

# Projects/, Work/, Chats/, Inbox/ -> Workspace/ (plan 241). Runs after the
# Notes/ move above, which fills Inbox/. The script keeps its own state file
# and prints each outcome once in hook mode, so any output is news.
if [ -f "$DIR/Vault/Scripts/migrate-to-workspace.sh" ]; then
  WS_RUN=0
  for old in Projects Work Chats Inbox; do
    { [ -e "$DIR/$old" ] || [ -L "$DIR/$old" ]; } && WS_RUN=1
  done
  if [ "$WS_RUN" = "1" ]; then
    WS_OUT="$(bash "$DIR/Vault/Scripts/migrate-to-workspace.sh" --hook 2>&1)"
    WS_NOTICE=""
    WS_RERUN="bash Vault/Scripts/migrate-to-workspace.sh"
    WS_NL=$'\n'
    case "$WS_OUT" in
      "") ;;
      "Workspace move: skipped, nothing moved. These folders are each a link"*) WS_NOTICE="Your old folders weren't moved into Workspace/ because one of them is a link to another folder. Move its contents by hand, or remove the link, then run: $WS_RERUN" ;;
      "Workspace move: not started. Git could not check"*) WS_NOTICE="Your old folders weren't moved into Workspace/ because Git couldn't check them for tracked files. Make sure Git works in this folder, then run: $WS_RERUN" ;;
      "Workspace move: skipped. Git still tracks"*) WS_NOTICE="Your old folders weren't moved into Workspace/ because git still tracks files in them. Run /update, then: $WS_RERUN" ;;
      "Workspace move: stopped, nothing moved."*) WS_NOTICE="Nothing was moved into Workspace/: some names clash. Run this to see them, sort them out, then run it again: $WS_RERUN" ;;
      "Workspace move: could not create"*|*"$WS_NL  could not move: "*) WS_NOTICE="Some items couldn't move into Workspace/. Close anything using them, then run: $WS_RERUN" ;;
      "Workspace move: moved "*) WS_NOTICE="Moved your projects, chats and inbox into Workspace/." ;;
    esac
    case "$WS_OUT" in
      *"${WS_NL}Left "*"Template/ in place"*) WS_NOTICE="${WS_NOTICE:+$WS_NOTICE }An old project template folder was left in place (Projects/Template/ or Work/Projects/Template/); delete it once you've checked nothing in it is yours." ;;
    esac
    case "$WS_NOTICE" in
      ""|"Moved your projects"*) ;;
      *) log_error "move into Workspace/ incomplete: $WS_OUT" ;;
    esac
    [ -n "$WS_NOTICE" ] && MIGRATE_NOTICE="${MIGRATE_NOTICE:+$MIGRATE_NOTICE
}$WS_NOTICE"
  fi
fi

SETTINGS="$DIR/Vault/Memory/onboarding-flags.json"
REQUIRED_KEYS="tier1_git_hooks tier1_env_copy tier1_node tier2_caveman tier2_plugin_context_mode tier2_plugin_document_skills tier2_plugin_skill_creator tier2_plugin_frontend_design tier1_notes_seed tier2_model_choice"

PLUGIN_SHORT=""
NONPLUGIN_KEYS=""
for k in $REQUIRED_KEYS; do
  case "$k" in
    tier2_plugin_*) PLUGIN_SHORT="$PLUGIN_SHORT ${k#tier2_plugin_}" ;;
    # Needs the user's answer, so nothing on disk can prove it for migration.
    tier2_model_choice) ;;
    *) NONPLUGIN_KEYS="$NONPLUGIN_KEYS $k" ;;
  esac
done
PLUGIN_SHORT="${PLUGIN_SHORT# }"
NONPLUGIN_KEYS="${NONPLUGIN_KEYS# }"
PLUGIN_NAMES=$(printf '%s' "$PLUGIN_SHORT" | tr '_' '-')
NONPLUGIN_KEYS_CSV=$(printf '%s' "$NONPLUGIN_KEYS" | sed 's/ /, /g')
PLUGIN_MAP_SEGMENT="tier2_plugin_$(printf '%s' "$PLUGIN_SHORT" | sed 's| |/|g')"

SKIPPABLE_KEYS="tier1_node tier2_caveman"

NO_FAKE_RULE="Never set an onboarding flag true unless its step really ran: write \"skipped\" where the key allows it, otherwise leave it unset."

if ! command -v jq >/dev/null 2>&1; then
  log_error "jq not found on PATH — auto-onboarding disabled"
  printf '{"hookSpecificOutput":{"hookEventName":"SessionStart","additionalContext":"%s"}}\n' \
    'AUTO-ONBOARDING SKIPPED: jq is not installed, so first-time setup cannot run. Tell the user in one line that jq must be installed and /onboard re-run, point them at Resources/Onboarding/SETUP.md, and then answer their original question normally. Do not attempt to install jq.'
  exit 0
fi

ONBOARDED_JSON="{}"
if [ -f "$SETTINGS" ]; then
  if jq empty "$SETTINGS" >/dev/null 2>&1; then
    ONBOARDED_JSON=$(jq -c '.onboarded // {}' "$SETTINGS" 2>/dev/null || echo "{}")
  else
    log_error "malformed onboarding-flags.json — treated as flag absent"
  fi
fi

# A plugin that is loaded and cached can be missing from Claude Code's install
# record (one plugin was, on two machines, on 30/09/2026), and the single
# startup read races the trust-prompt auto-install.
PLUGIN_RECORD_STATE="absent"
INSTALLED_IDS=""
FOREIGN_ONLY_IDS=""
# Plugins root: a non-empty CLAUDE_CODE_PLUGIN_CACHE_DIR replaces it outright,
# not just cache/ (plugins/loading.md). Otherwise it is plugins/ under the config
# dir: CLAUDE_CONFIG_DIR when set, which moves the whole config tree
# (env-vars.md) so neither HOME nor USERPROFILE is consulted; else .claude under
# the home Claude Code itself resolves, as validator Check 23 does: USERPROFILE
# first on Windows (Node's os.homedir(), not a custom Git Bash HOME), HOME first
# elsewhere.
PLUGIN_ROOT="${CLAUDE_CODE_PLUGIN_CACHE_DIR:-}"
if [ -z "$PLUGIN_ROOT" ]; then
  PLUGIN_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-}"
  if [ -z "$PLUGIN_CONFIG_DIR" ]; then
    case "$(uname -s 2>/dev/null)" in
      MINGW*|MSYS*|CYGWIN*) PLUGIN_HOME="${USERPROFILE:-${HOME:-}}" ;;
      *) PLUGIN_HOME="${HOME:-${USERPROFILE:-}}" ;;
    esac
    [ -n "$PLUGIN_HOME" ] && PLUGIN_CONFIG_DIR="$PLUGIN_HOME/.claude"
  fi
  [ -n "$PLUGIN_CONFIG_DIR" ] && PLUGIN_ROOT="$PLUGIN_CONFIG_DIR/plugins"
fi
if [ -z "$PLUGIN_ROOT" ]; then
  PLUGIN_RECORD_STATE="unrecognised"
  log_error "no CLAUDE_CODE_PLUGIN_CACHE_DIR, CLAUDE_CONFIG_DIR, HOME or USERPROFILE — plugin install record unlocatable, plugin keys fall back to flags-file semantics"
else
  if command -v cygpath >/dev/null 2>&1; then
    PLUGIN_ROOT=$(cygpath -u "$PLUGIN_ROOT" 2>/dev/null || echo "$PLUGIN_ROOT")
  fi
  PLUGIN_RECORD="$PLUGIN_ROOT/installed_plugins.json"
  if [ -f "$PLUGIN_RECORD" ]; then
    # A v2 record is {"version": 2, "plugins": {"<id>": [ ... ]}}.
    if [ "$(jq_lines '.version // empty' "$PLUGIN_RECORD" 2>/dev/null)" = "2" ] \
      && [ "$(jq_lines '.plugins | type' "$PLUGIN_RECORD" 2>/dev/null)" = "object" ]; then
      PLUGIN_RECORD_STATE="ok"
      # Empty entry arrays do occur.
      INSTALLED_IDS=$(jq_lines '.plugins | to_entries[] | select(.value | length > 0) | .key' "$PLUGIN_RECORD" 2>/dev/null)
      # Foreign-only: every row is local or project scope for another project.
      # Those plugins are not installed here, whatever the shared cache holds.
      FOREIGN_ONLY_IDS=$(jq_lines --arg here "$PROJECT_PATH" '.plugins | to_entries[]
        | select(.value | type == "array" and length > 0
            and all((.scope == "local" or .scope == "project")
              and (.projectPath | type == "string" and length > 0)
              and .projectPath != $here))
        | .key' "$PLUGIN_RECORD" 2>/dev/null)
    else
      PLUGIN_RECORD_STATE="unrecognised"
      log_error "installed_plugins.json is not a recognised v2 record — plugin keys fall back to flags-file semantics"
    fi
  fi
fi

ENABLED_IDS=$(jq_lines '.enabledPlugins | keys[]' "$DIR/.claude/settings.json" 2>/dev/null || echo "")

# Cache layout: cache/<marketplace>/<name>/<version>/.
plugin_cached() {
  local d
  [ -n "$PLUGIN_ROOT" ] || return 1
  case "$1" in *@*) ;; *) return 1 ;; esac
  for d in "$PLUGIN_ROOT/cache/${1#*@}/${1%%@*}"/*/; do
    [ -d "$d" ] || continue
    [ -n "$(ls -A "$d" 2>/dev/null)" ] && return 0
  done
  return 1
}

PLUGINS_PRESENT=""
ALL_PLUGINS_INSTALLED=true
for p in $PLUGIN_NAMES caveman; do
  pid=$(printf '%s\n' "$ENABLED_IDS" | grep -m1 -e "^$p@" || echo "")
  if [ -n "$pid" ] && ! printf '%s\n' "$FOREIGN_ONLY_IDS" | grep -qxF "$pid" \
    && { { [ "$PLUGIN_RECORD_STATE" = "ok" ] && printf '%s\n' "$INSTALLED_IDS" | grep -qxF "$pid"; } || plugin_cached "$pid"; }; then
    PLUGINS_PRESENT="$PLUGINS_PRESENT $p"
  else
    ALL_PLUGINS_INSTALLED=false
  fi
done

plugin_key_present() {
  local short
  short=$(printf '%s' "${1#tier2_plugin_}" | tr '_' '-')
  case " $PLUGINS_PRESENT " in *" $short "*) return 0 ;; esac
  return 1
}

PLUGIN_SNAPSHOT="$DIR/Vault/Memory/.onboarding-plugin-snapshot"
PLUGIN_GRACE=false
SNAP_NEW=$(jq -r '.enabledPlugins // {} | to_entries[] | select(.value == true) | .key' "$DIR/.claude/settings.json" 2>/dev/null | tr -d '\r' | sort)
SNAP_OLD=""
[ -f "$PLUGIN_SNAPSHOT" ] && SNAP_OLD=$(tr -d '\r' < "$PLUGIN_SNAPSHOT" 2>/dev/null)
if [ ! -f "$PLUGIN_SNAPSHOT" ] || [ "$SNAP_OLD" != "$SNAP_NEW" ]; then
  mkdir -p "$DIR/Vault/Memory" 2>/dev/null || true
  if printf '%s\n' "$SNAP_NEW" > "$PLUGIN_SNAPSHOT" 2>/dev/null; then
    PLUGIN_GRACE=true
  else
    log_error "could not write .onboarding-plugin-snapshot — plugin checks run without the settings-change grace"
  fi
fi

# Dates come from jq, which is already required, so no GNU/BSD `date` split.
TODAY=$(jq -rn 'now | strftime("%Y-%m-%d")' 2>/dev/null | tr -d '\r')
SNOOZE_UNTIL=$(jq -rn '(now + 30 * 86400) | strftime("%Y-%m-%d")' 2>/dev/null | tr -d '\r')

snooze_active() {
  local s
  [ -n "$TODAY" ] || return 1
  s=$(printf '%s' "$ONBOARDED_JSON" | jq_lines --arg k "$1" '.[$k] | if type == "object" and (.snoozed_until | type) == "string" and (.snoozed_until | length) == 10 then .snoozed_until else "" end' 2>/dev/null)
  case "$s" in
    [0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]) ;;
    *) return 1 ;;
  esac
  [[ "$s" < "$TODAY" ]] && return 1
  return 0
}

FIRST_RUN=false
[ "$(printf '%s' "$ONBOARDED_JSON" | jq_lines 'if type == "object" then length else 0 end' 2>/dev/null)" = "0" ] && FIRST_RUN=true

all_complete=true
missing=""
missing_plugins=""
for k in $REQUIRED_KEYS; do
  v=$(printf '%s' "$ONBOARDED_JSON" | jq_lines --arg k "$k" '.[$k] // false | if type == "object" then "{}" else tostring end' 2>/dev/null)
  case "$k" in
    tier2_plugin_*)
      plugin_key_present "$k" && continue
      [ "$PLUGIN_GRACE" = "true" ] && continue
      [ "$v" = "skipped" ] && continue
      snooze_active "$k" && continue
      [ "$PLUGIN_RECORD_STATE" = "unrecognised" ] && [ "$v" = "true" ] && continue
      all_complete=false
      missing="$missing $k"
      missing_plugins="$missing_plugins $k"
      continue
      ;;
  esac
  if [ "$v" = "true" ]; then
    continue
  fi
  case " $SKIPPABLE_KEYS " in
    *" $k "*) [ "$v" = "skipped" ] && continue ;;
  esac
  case "$k" in
    tier2_*) snooze_active "$k" && continue ;;
    tier1_*) FIRST_RUN=true ;;
  esac
  all_complete=false
  missing="$missing $k"
done

if [ "$all_complete" = "true" ]; then emit_silent; fi

# Plugins are never an agent step: auto mode blocks `claude plugin install`
# through Bash (not in docs) and the agent cannot run /plugin.
PLUGIN_LINE=""
if [ -n "$missing_plugins" ]; then
  n=0
  names=""
  cmds=""
  for k in $missing_plugins; do
    name=$(printf '%s' "${k#tier2_plugin_}" | tr '_' '-')
    pid=$(printf '%s\n' "$ENABLED_IDS" | grep -m1 -e "^$name@" | tr -d '\r')
    [ -n "$pid" ] || pid="$name"
    repo=""
    case "$pid" in
      *@*) repo=$(jq -r --arg m "${pid#*@}" '.extraKnownMarketplaces[$m].source.repo // empty' "$DIR/.claude/settings.json" 2>/dev/null | tr -d '\r') ;;
    esac
    [ -n "$repo" ] && cmds="$cmds; /plugin marketplace add $repo"
    cmds="$cmds; /plugin install $pid"
    names="$names, $name"
    n=$((n + 1))
  done
  PLUGIN_LINE="$n plugin(s) declared in settings aren't installed: ${names#, }. To install, run: ${cmds#; }"
fi

topup_action() {
  printf '%s' "ACTION: ${3}Answer the user's message first and in full. Do not mention setup before the answer. After the answer, add the following, one line each, as written:
$1
Then silently write {\"snoozed_until\":\"$SNOOZE_UNTIL\"} under 'onboarded' in Vault/Memory/onboarding-flags.json (read-modify-write, preserve other keys) for each of these keys, so the line shows once and returns after that date: $(printf '%s' "${2# }" | sed 's/ /, /g'). Never install a plugin yourself: the user runs the /plugin commands."
}

if [ "$FIRST_RUN" != "true" ]; then
  SETUP_ITEMS=""
  case " $missing " in *" tier2_caveman "*) SETUP_ITEMS="Caveman" ;; esac
  case " $missing " in *" tier2_model_choice "*) SETUP_ITEMS="${SETUP_ITEMS:+$SETUP_ITEMS, }Fable access check" ;; esac
  TOPUP_LINES="$PLUGIN_LINE"
  if [ -n "$SETUP_ITEMS" ]; then
    TOPUP_LINES="${TOPUP_LINES:+$TOPUP_LINES
}Setup not finished: $SETUP_ITEMS — run /onboard when convenient."
  fi
  CTX="=== AUTO-ONBOARDING: TOP-UP ===

Missing flags:$missing

$(topup_action "$TOPUP_LINES" "$missing" "")

$NO_FAKE_RULE"
  emit_context "$CTX"
fi

TIER1_GIT="skipped (not a git repo)"
if [ -d "$DIR/.git" ]; then
  CURRENT=$(git -C "$DIR" config --get core.hooksPath 2>/dev/null || echo "")
  if [ "$CURRENT" = ".githooks" ]; then
    TIER1_GIT="already set"
  else
    if git -C "$DIR" config core.hooksPath .githooks 2>/dev/null; then
      TIER1_GIT="set to .githooks"
    else
      TIER1_GIT="FAILED to set"
    fi
  fi
fi

TIER1_ENV="no .env.example found"
if [ -f "$DIR/.env" ]; then
  TIER1_ENV="exists"
elif [ -f "$DIR/.env.example" ]; then
  if [ ! -e "$DIR/.env" ] && [ ! -L "$DIR/.env" ] && (umask 077 && cp "$DIR/.env.example" "$DIR/.env") 2>/dev/null; then
    TIER1_ENV="created from .env.example"
  else
    TIER1_ENV="FAILED to copy"
  fi
fi

TIER1_NOTES="no Notes.example.md found"
if [ -f "$DIR/Workspace/Inbox/Notes.md" ]; then
  TIER1_NOTES="exists"
elif [ -f "$DIR/Inbox/Notes.md" ] || [ -f "$DIR/Inbox/Personal/Notes.md" ] || [ -f "$DIR/Inbox/Team/Notes.md" ] || [ -f "$DIR/Notes/Personal/Notes.md" ]; then
  # Seeding now would clash with the old Notes.md when it moves.
  TIER1_NOTES="skipped, an old Notes.md not yet moved to Workspace/Inbox/"
elif [ -f "$DIR/Resources/Onboarding/Notes.example.md" ]; then
  mkdir -p "$DIR/Workspace/Inbox" 2>/dev/null || true
  if cp "$DIR/Resources/Onboarding/Notes.example.md" "$DIR/Workspace/Inbox/Notes.md" 2>/dev/null; then
    TIER1_NOTES="created from Notes.example.md"
  else
    TIER1_NOTES="FAILED to copy"
  fi
fi

if command -v node >/dev/null 2>&1; then
  TIER1_NODE="present ($(node --version 2>/dev/null || echo unknown))"
  NODE_OK=true
else
  TIER1_NODE="MISSING"
  NODE_OK=false
fi

behavioural_pass=true
[ "$TIER1_GIT" = "already set" ] || behavioural_pass=false
[ "$TIER1_ENV" = "exists" ] || behavioural_pass=false
[ "$TIER1_NOTES" = "exists" ] || behavioural_pass=false
[ "$NODE_OK" = "true" ] || behavioural_pass=false
[ "$ALL_PLUGINS_INSTALLED" = "true" ] || behavioural_pass=false

if [ "$behavioural_pass" = "true" ]; then
  CTX="=== AUTO-ONBOARDING: MIGRATION ===

All onboarding signals already pass on disk but Vault/Memory/onboarding-flags.json has no onboarded flags.

ACTION (silent — before responding to user):
1. Read Vault/Memory/onboarding-flags.json (create with {} if absent).
2. Merge in 'onboarded' object with all these keys set true: $NONPLUGIN_KEYS_CSV. Write nothing for the tier2_plugin_* keys: they are read from Claude Code's install state. Write nothing for tier2_model_choice: it needs the user's answer, and the next session asks for it.
3. Write back. Do NOT narrate. Then handle the user's original message normally.

$NO_FAKE_RULE Here every step's result is already on disk, so setting these keys true in step 2 is not faking."
  emit_context "$CTX"
fi

STEPS=""
case " $missing " in *" tier2_model_choice "*) STEPS="$STEPS 6" ;; esac
case " $missing " in *" tier1_node "*|*" tier2_caveman "*) STEPS="$STEPS 7" ;; esac
STEPS="${STEPS# }"

# `set --` inside a function only rebinds that function's positional parameters.
fmt_steps() {
  set -- $1
  case "$#" in
    0) ;;
    1) printf 'Step %s' "$1" ;;
    2) printf 'Steps %s and %s' "$1" "$2" ;;
  esac
}
STEPS_PHRASE=$(fmt_steps "$STEPS")

PLUGIN_CLOSE=""
if [ -n "$PLUGIN_LINE" ]; then
  PLUGIN_CLOSE="add this line as written:
$PLUGIN_LINE
then silently write {\"snoozed_until\":\"$SNOOZE_UNTIL\"} under 'onboarded' for each of these keys: $(printf '%s' "${missing_plugins# }" | sed 's/ /, /g'). Never install a plugin yourself: the user runs the /plugin commands. Then "
fi

if [ -z "$STEPS" ] && [ -n "$PLUGIN_LINE" ]; then
  ACTION=$(topup_action "$PLUGIN_LINE" "$missing_plugins" "First, silently (no narration), apply the flag→step map below to each missing tier1_* key under 'onboarded' in Vault/Memory/onboarding-flags.json (read-modify-write, preserve other keys). Then: ")
elif [ -z "$STEPS" ]; then
  ACTION="ACTION (silent — before responding to user): no onboarding steps are outstanding. Every missing flag above is a Tier 1 key this hook performs itself, so only the flag writes remain: apply the flag→step map below and set each missing key under 'onboarded' in Vault/Memory/onboarding-flags.json (read-modify-write, preserve other keys). Run no onboard.md step and do NOT narrate. Then handle the user's original message normally."
else
  ACTION="ACTION: Tell user one line: 'First-time setup detected — running onboarding (~1 min). Then I will handle your question.' Then execute the steps in .claude/commands/onboard.md ($STEPS_PHRASE) — those and no others, whatever else that file documents. For each missing non-plugin flag above, complete the matching step and set that key to true under 'onboarded' in Vault/Memory/onboarding-flags.json (read-modify-write, preserve other keys). One-line narration per step ('Caveman ok'). If Node MISSING, follow onboard.md Step 7's Node branch for this platform (never install Node on macOS or Linux), and if Node is still unavailable write tier1_node and tier2_caveman as the string \"skipped\" (never true) — this records Caveman as attempted and deliberately not run, which resolves both keys instead of re-triggering onboarding every session — and note that nothing else is waiting on Node: Caveman is the only step that needs it. Never stop onboarding because Node is missing. If Step 7 finds caveman@caveman not installed, print its /plugin commands for the user and write a snooze object for tier2_caveman, as onboard.md Step 7 says — never install it yourself. On any step failure: one-line warning, continue, do not set that flag. After all attempted, ${PLUGIN_CLOSE}add one line pointing at the onboarding guide — 'Your onboarding guide is at Resources/Learn/index.html; ask me how to use the system any time and I will open it.' — and do not open it now; then pivot to user's original message ('Setup done. On your question: ...')."
fi

CTX="=== AUTO-ONBOARDING TRIGGERED ===

Tier 1 (done by hook): git=$TIER1_GIT; env=$TIER1_ENV; node=$TIER1_NODE; notes=$TIER1_NOTES; hooks=$TIER1_HOOKS.
Missing flags:$missing

$ACTION

Flag→step map: tier1_git_hooks/tier1_env_copy/tier1_notes_seed = hook already ran (set true unless the Tier 1 line reports FAILED for that key — for the two copy keys both 'exists' and 'created from ...' set it true); for tier1_notes_seed and tier1_env_copy there is one further case — if the Tier 1 line reports notes=no Notes.example.md found (for tier1_notes_seed) or env=no .env.example found (for tier1_env_copy), the tracked sample is missing from a partial pull, so leave that key unset rather than true and the step retries after the next pull; the same goes for notes=skipped, an old Notes.md not yet moved to Workspace/Inbox/; tier1_node = set true iff Node present, else \"skipped\" if the user declines or cannot install it (never true); $PLUGIN_MAP_SEGMENT = no onboard.md step — plugin keys are read from Claude Code's install state; the only values you ever write to one are \"skipped\" (the user does not want it) or a snooze object {\"snoozed_until\":\"YYYY-MM-DD\"}; tier2_caveman = Step 7 + '/caveman lite' once caveman@caveman is confirmed installed (if it isn't, the user runs the /plugin commands and the key gets a snooze object, never true), or \"skipped\" alongside tier1_node when Node is unavailable; tier2_model_choice = Step 6's Fable access question, set true once the user has answered and Step 6 has acted on the answer (\"skipped\" if they decline to answer). hooks= is informational only; it never gates or sets any flag. $NO_FAKE_RULE"

emit_context "$CTX"
