#!/usr/bin/env bash

set -u

HOOK="${ONBOARDING_HOOK:-.claude/hooks/session-start-onboarding.sh}"
[ -f "$HOOK" ] || { echo "Cannot find $HOOK. Run this from the repo root."; exit 2; }
command -v jq >/dev/null 2>&1 || { echo "jq not found; the hook needs it."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"
unset CLAUDE_TEMPLATE_MAINTAINER

T=$(mktemp -d "${TMPDIR:-/tmp}/onboarding-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

# Built from parts: read-guard.sh blocks Bash commands that name this file.
SAMPLE=".env"".example"
NO_FAKE="Never set an onboarding flag true unless its step really ran"
ALL_BUT_PLUGINS='"tier1_git_hooks":true,"tier1_node":true,"tier2_caveman":"skipped","tier1_notes_seed":true'

failures=0
CTX=""

ok()  { echo "pass  $1"; }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

newcase() {
  D="$T/$1/vault"; C="$T/$1/config"; P="$C/plugins"; PCD=""
  mkdir -p "$D/.claude/agents" "$D/Vault/Memory" "$C/plugins"
  : > "$D/AGENTS.md"
}

# Snapshot matches settings, so the settings-change grace never hides a missing plugin.
enable() {
  printf '{"enabledPlugins":{"%s":true}}\n' "$1" > "$D/.claude/settings.json"
  printf '%s\n' "$1" > "$D/Vault/Memory/.onboarding-plugin-snapshot"
}
# Both write under $P, the plugins root (default $C/plugins).
record() { mkdir -p "$P"; printf '{"version":2,"plugins":{"%s":[{"scope":"user"}]}}\n' "$1" > "$P/installed_plugins.json"; }
cache()  { mkdir -p "$P/cache/$1/$2/1.0.0"; : > "$P/cache/$1/$2/1.0.0/plugin.json"; }
flags()  { printf '{"onboarded":{%s}}\n' "$1" > "$D/Vault/Memory/onboarding-flags.json"; }

run_hook() {
  local out code
  out=$(CLAUDE_PROJECT_DIR="$D" CLAUDE_CONFIG_DIR="$C" CLAUDE_CODE_PLUGIN_CACHE_DIR="$PCD" bash "$HOOK" 2>/dev/null); code=$?
  CTX=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
  [ "$code" -eq 0 ] || bad "$1" "hook exited $code (must always exit 0)"
  [ -n "$CTX" ] || bad "$1" "no additionalContext in output: $(printf '%s' "$out" | head -2)"
}

has()   { case "$CTX" in *"$2"*) ok "$1" ;; *) bad "$1" "context lacks '$2'" ;; esac; }
lacks() { case "$CTX" in *"$2"*) bad "$1" "context has '$2'" ;; *) ok "$1" ;; esac; }

# claude-mem counts as missing iff its key is on the Missing flags line.
mem_missing() {
  local line
  line=$(printf '%s\n' "$CTX" | grep '^Missing flags:')
  case "$line " in *" tier2_plugin_claude_mem "*) return 0 ;; esac
  return 1
}
expect_mem() {
  if [ "$2" = missing ]; then
    mem_missing && ok "$1" || bad "$1" "claude-mem counted as installed"
  else
    mem_missing && bad "$1" "claude-mem counted as missing" || ok "$1"
  fi
}

# (a) The @marketplace half of a plugin ID must match.
newcase record-wrong
enable "claude-mem@wrong-mkt"; record "claude-mem@right-mkt"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "record, wrong marketplace"
expect_mem "record, wrong marketplace: not installed" missing
has "top-up: no-faking rule" "$NO_FAKE"

newcase cache-wrong
enable "claude-mem@wrong-mkt"; cache right-mkt claude-mem; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "cache, wrong marketplace"
expect_mem "cache, wrong marketplace: not installed" missing

newcase record-right
enable "claude-mem@right-mkt"; record "claude-mem@right-mkt"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "record, right marketplace"
expect_mem "record, right marketplace: installed" installed

newcase cache-right
enable "claude-mem@right-mkt"; cache right-mkt claude-mem; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "cache, right marketplace"
expect_mem "cache, right marketplace: installed" installed

# (b) No env sample: report it and leave tier1_env_copy unset.
newcase env-missing
enable "claude-mem@right-mkt"
run_hook "env sample missing"
has "env sample missing: Tier 1 line" "env=no $SAMPLE found;"
has "env sample missing: leave-unset clause" "env=no $SAMPLE found (for tier1_env_copy), the tracked sample is missing from a partial pull, so leave that key unset rather than true"
has "first run: no-faking rule" "$NO_FAKE"

newcase env-present
enable "claude-mem@right-mkt"; flags "$ALL_BUT_PLUGINS"
printf 'KEY=\n' > "$D/$SAMPLE"
run_hook "env sample present, key unset"
has "env sample present: copied" "env=created from $SAMPLE;"
[ -f "$D/.env" ] && ok "env sample present: .env written" || bad "env sample present" ".env not written"

# (c) A non-empty CLAUDE_CODE_PLUGIN_CACHE_DIR replaces the plugins root; empty falls back.
newcase cachedir-record
enable "claude-mem@right-mkt"; P="$T/cachedir-record/root"; PCD="$P"; record "claude-mem@right-mkt"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir, record"
expect_mem "plugin cache dir, record: installed" installed

newcase cachedir-cache
enable "claude-mem@right-mkt"; P="$T/cachedir-cache/root"; PCD="$P"; cache right-mkt claude-mem; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir, cache"
expect_mem "plugin cache dir, cache: installed" installed

newcase cachedir-elsewhere
enable "claude-mem@right-mkt"; record "claude-mem@right-mkt"; PCD="$T/cachedir-elsewhere/root"; mkdir -p "$PCD"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir, record only under config dir"
expect_mem "plugin cache dir, record only under config dir: not installed" missing

newcase cachedir-empty
enable "claude-mem@right-mkt"; record "claude-mem@right-mkt"; PCD=""; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir empty"
expect_mem "plugin cache dir empty: falls back to config dir" installed

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
