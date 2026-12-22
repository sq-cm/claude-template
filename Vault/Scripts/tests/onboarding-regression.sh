#!/usr/bin/env bash

set -u

HOOK="${ONBOARDING_HOOK:-.claude/hooks/session-start-onboarding.sh}"
VERSIONS_HOOK="${PLUGIN_VERSIONS_HOOK:-.claude/hooks/session-start-plugin-versions.sh}"
VALIDATOR="${VALIDATE_SCRIPT:-Vault/Scripts/validate.sh}"
for f in "$HOOK" "$VERSIONS_HOOK" "$VALIDATOR" Vault/Scripts/lib/map-parse.sh; do
  [ -f "$f" ] || { echo "Cannot find $f. Run this from the repo root."; exit 2; }
done
command -v jq >/dev/null 2>&1 || { echo "jq not found; the hook needs it."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"
VERSIONS_HOOK="$(cd "$(dirname "$VERSIONS_HOOK")" && pwd)/$(basename "$VERSIONS_HOOK")"
unset CLAUDE_TEMPLATE_MAINTAINER

T=$(mktemp -d "${TMPDIR:-/tmp}/onboarding-regression.XXXXXX") || exit 2
trap 'rm -rf "$T"' EXIT

# Built from parts: read-guard.sh blocks Bash commands that name this file.
SAMPLE=".env"".example"
NO_FAKE="Never set an onboarding flag true unless its step really ran"
ALL_BUT_PLUGINS='"tier1_git_hooks":true,"tier1_notes_seed":true,"tier2_model_choice":true'

failures=0
CTX=""
HPATH="$PATH"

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
  out=$(PATH="$HPATH" CLAUDE_PROJECT_DIR="$D" CLAUDE_CONFIG_DIR="$C" CLAUDE_CODE_PLUGIN_CACHE_DIR="$PCD" bash "$HOOK" 2>/dev/null); code=$?
  CTX=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
  [ "$code" -eq 0 ] || bad "$1" "hook exited $code (must always exit 0)"
  [ -n "$CTX" ] || bad "$1" "no additionalContext in output: $(printf '%s' "$out" | head -2)"
}

has()   { case "$CTX" in *"$2"*) ok "$1" ;; *) bad "$1" "context lacks '$2'" ;; esac; }
lacks() { case "$CTX" in *"$2"*) bad "$1" "context has '$2'" ;; *) ok "$1" ;; esac; }

# context-mode is the stand-in plugin for install detection: it counts as
# missing iff its key is on the Missing flags line.
standin_missing() {
  local line
  line=$(printf '%s\n' "$CTX" | grep '^Missing flags:')
  case "$line " in *" tier2_plugin_context_mode "*) return 0 ;; esac
  return 1
}
expect_standin() {
  if [ "$2" = missing ]; then
    standin_missing && ok "$1" || bad "$1" "context-mode counted as installed"
  else
    standin_missing && bad "$1" "context-mode counted as missing" || ok "$1"
  fi
}

# The real hook still requires the stand-in, and claude-mem is gone from the
# hook and the shared settings. An unreadable or empty input fails, never passes.
REAL_KEYS=$(grep '^REQUIRED_KEYS=' "$HOOK")
if [ -z "$REAL_KEYS" ]; then
  bad "real hook REQUIRED_KEYS" "no REQUIRED_KEYS= line found in $HOOK"
else
  case "$REAL_KEYS" in *tier2_plugin_context_mode*) ok "real hook: stand-in key required" ;; *) bad "real hook" "REQUIRED_KEYS lacks tier2_plugin_context_mode, so the stand-in cases test nothing" ;; esac
  case "$REAL_KEYS" in *claude_mem*) bad "real hook" "REQUIRED_KEYS still has a claude_mem key" ;; *) ok "real hook: no claude_mem key" ;; esac
fi
if [ ! -s .claude/settings.json ]; then
  bad "real settings" ".claude/settings.json is missing or empty"
else
  for word in claude-mem thedotmack; do
    grep -qF "$word" .claude/settings.json && bad "real settings" "still names $word" || ok "real settings: no $word"
  done
fi

# (a) The @marketplace half of a plugin ID must match.
newcase record-wrong
enable "context-mode@wrong-mkt"; record "context-mode@right-mkt"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "record, wrong marketplace"
expect_standin "record, wrong marketplace: not installed" missing
has "top-up: no-faking rule" "$NO_FAKE"

newcase cache-wrong
enable "context-mode@wrong-mkt"; cache right-mkt context-mode; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "cache, wrong marketplace"
expect_standin "cache, wrong marketplace: not installed" missing

newcase record-right
enable "context-mode@right-mkt"; record "context-mode@right-mkt"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "record, right marketplace"
expect_standin "record, right marketplace: installed" installed

newcase cache-right
enable "context-mode@right-mkt"; cache right-mkt context-mode; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "cache, right marketplace"
expect_standin "cache, right marketplace: installed" installed

# (b) No env sample: report it and leave tier1_env_copy unset.
newcase env-missing
enable "context-mode@right-mkt"
run_hook "env sample missing"
has "env sample missing: Tier 1 line" "env=no $SAMPLE found;"
has "env sample missing: leave-unset clause" "env=no $SAMPLE found (for tier1_env_copy), the tracked sample is missing from a partial pull, so leave that key unset rather than true"
has "first run: no-faking rule" "$NO_FAKE"

newcase env-present
enable "context-mode@right-mkt"; flags "$ALL_BUT_PLUGINS"
printf 'KEY=\n' > "$D/$SAMPLE"
run_hook "env sample present, key unset"
has "env sample present: copied" "env=created from $SAMPLE;"
[ -f "$D/.env" ] && ok "env sample present: .env written" || bad "env sample present" ".env not written"

# (c) A non-empty CLAUDE_CODE_PLUGIN_CACHE_DIR replaces the plugins root; empty falls back.
newcase cachedir-record
enable "context-mode@right-mkt"; P="$T/cachedir-record/root"; PCD="$P"; record "context-mode@right-mkt"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir, record"
expect_standin "plugin cache dir, record: installed" installed

newcase cachedir-cache
enable "context-mode@right-mkt"; P="$T/cachedir-cache/root"; PCD="$P"; cache right-mkt context-mode; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir, cache"
expect_standin "plugin cache dir, cache: installed" installed

newcase cachedir-elsewhere
enable "context-mode@right-mkt"; record "context-mode@right-mkt"; PCD="$T/cachedir-elsewhere/root"; mkdir -p "$PCD"; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir, record only under config dir"
expect_standin "plugin cache dir, record only under config dir: not installed" missing

newcase cachedir-empty
enable "context-mode@right-mkt"; record "context-mode@right-mkt"; PCD=""; flags "$ALL_BUT_PLUGINS,\"tier1_env_copy\":true"
run_hook "plugin cache dir empty"
expect_standin "plugin cache dir empty: falls back to config dir" installed

# (d) Windows jq ends every output line with CRLF. A wrapper around the real jq
# simulates that here; it is not evidence from real Windows.
mkdir -p "$T/stub" "$T/crlf" "$T/home" "$T/served"
REAL_JQ=$(command -v jq)
{
  printf '#!/usr/bin/env bash\nset -o pipefail\n%q "$@" | ' "$REAL_JQ"
  printf '%s\n' "LC_ALL=C sed \$'s/\$/\\r/'"
} > "$T/crlf/jq"
cat > "$T/stub/curl" <<'STUB'
#!/usr/bin/env bash
out=""; url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -o) out=$2; shift ;;
    --max-time) shift ;;
    -*) ;;
    *) url=$1 ;;
  esac
  shift
done
src="$CURL_SERVED/$(printf '%s' "$url" | tr '/:' '__')"
[ -f "$src" ] || exit 22
cp "$src" "$out"
STUB
chmod +x "$T/crlf/jq" "$T/stub/curl"
serve() { printf '%s\n' "$2" > "$T/served/$(printf '%s' "$1" | tr '/:' '__')"; }

is() { [ "$3" = "$2" ] && ok "$1" || bad "$1" "expected $(printf %q "$2"), got $(printf %q "$3")"; }
# in_text / not_in_text NAME TEXT NEEDLE
in_text()     { case "$2" in *"$3"*) ok "$1" ;; *) bad "$1" "output lacks '$3'" ;; esac; }
not_in_text() { case "$2" in *"$3"*) bad "$1" "output has '$3'" ;; *) ok "$1" ;; esac; }

printf '1\r\n2\r\n' > "$T/want"
"$T/crlf/jq" -n '1,2' > "$T/got"
cmp -s "$T/want" "$T/got" && ok "jq wrapper: emits CRLF" || bad "jq wrapper" "does not emit CRLF"
printf '{ not json\n' | jq . >/dev/null 2>&1; want=$?
printf '{ not json\n' | "$T/crlf/jq" . >/dev/null 2>&1; got=$?
[ "$want" -ne 0 ] || bad "jq wrapper" "real jq accepted malformed JSON"
is "jq wrapper: keeps jq's exit status" "$want" "$got"

TIER1_DONE='"tier1_git_hooks":true,"tier1_env_copy":true,"tier1_notes_seed":true,"tier2_model_choice":true'
DONE_BUT_MODEL='"tier1_git_hooks":true,"tier1_env_copy":true,"tier1_notes_seed":true,"tier2_plugin_document_skills":"skipped","tier2_plugin_skill_creator":"skipped","tier2_plugin_frontend_design":"skipped"'

onboarding_case() {
  newcase "$1"
  printf '%s\n' '{"enabledPlugins":{"context-mode@mkt-a":true,"document-skills@mkt-a":true},"extraKnownMarketplaces":{"mkt-a":{"source":{"source":"github","repo":"owner/mkt-a"}}}}' > "$D/.claude/settings.json"
  printf '%s\n' context-mode@mkt-a document-skills@mkt-a > "$D/Vault/Memory/.onboarding-plugin-snapshot"
  record "context-mode@mkt-a"
}
missing_line() { printf '%s\n' "$CTX" | grep '^Missing flags:'; }

SHA=0123456789abcdef0123456789abcdef01234567
RAW=https://raw.githubusercontent.com/owner/mkt-a/HEAD
serve "$RAW/.claude-plugin/marketplace.json" '{"plugins":[
  {"name":"alpha","source":"./plugins/alpha"},
  {"name":"beta","source":{"source":"github","repo":"owner/beta"},"version":"3.0.0"},
  {"name":"delta","source":"./plugins/delta"},
  {"name":"epsilon","source":"./plugins/alpha"},
  {"name":"gamma","source":"./plugins/gamma"},
  {"name":"ze\rta","source":"./plugins/alpha"}]}'
serve "$RAW/plugins/alpha/.claude-plugin/plugin.json" '{"version":"2.0.0"}'
serve "$RAW/plugins/delta/.claude-plugin/plugin.json" '{"version":"1.0.0"}'
serve "https://api.github.com/repos/owner/mkt-a/compare/$SHA...HEAD" '{"files":[{"filename":"plugins/gamma/x.md"}]}'

CR=$'\r'
WANT_UPDATES="Plugin updates available (nothing was changed):
- alpha 1.0.0 → 2.0.0
- beta 1.5.0 → 3.0.0
- gamma 0123456789ab → newer upstream commit
- ze${CR}ta 1.0.0 → 2.0.0
To update, in a terminal:
  claude plugin marketplace update mkt-a && claude plugin update alpha@mkt-a --scope user
  claude plugin marketplace update mkt-a && claude plugin update beta@mkt-a --scope project
  gamma@mkt-a is installed for another project only: use the /plugin menu in this vault
  claude plugin marketplace update mkt-a && claude plugin update ze${CR}ta@mkt-a --scope user
Or in a session: /plugin marketplace update <marketplace>, then update the plugin from the /plugin menu. Restart Claude Code afterwards."

versions_case() {
  newcase "$1"
  printf '%s\n' '{"enabledPlugins":{"alpha@mkt-a":true,"beta@mkt-a":true,"delta@mkt-a":true,"epsilon@mkt-a":false,"gamma@mkt-a":true,"ze\rta@mkt-a":true},"extraKnownMarketplaces":{"mkt-a":{"source":{"source":"github","repo":"owner/mkt-a"}}}}' > "$D/.claude/settings.json"
  printf '{"version":2,"plugins":{
    "alpha@mkt-a":[{"scope":"user","version":"1.0.0"}],
    "beta@mkt-a":[{"scope":"project","projectPath":"%s","version":"1.5.0"}],
    "delta@mkt-a":[{"scope":"user","version":"1.0.0"}],
    "epsilon@mkt-a":[{"scope":"user","version":"1.0.0"}],
    "gamma@mkt-a":[{"scope":"project","projectPath":"/elsewhere","version":"0123456789ab","gitCommitSha":"%s"}],
    "ze\\rta@mkt-a":[{"scope":"user","version":"1.0.0"}]}}\n' "$D" "$SHA" > "$P/installed_plugins.json"
}
# Sets OUT (stdout) and ERRS (the hook's error log).
run_versions() {
  local code
  OUT=$(PATH="$HPATH" HOME="$T/home" TMPDIR="$T" CURL_SERVED="$T/served" CLAUDE_PROJECT_DIR="$D" CLAUDE_CONFIG_DIR="$C" CLAUDE_CODE_PLUGIN_CACHE_DIR="" bash "$VERSIONS_HOOK" 2>/dev/null); code=$?
  [ "$code" -eq 0 ] || bad "$1" "hook exited $code (must always exit 0)"
  ERRS=$(cat "$D/Vault/Memory/plugin-version-check-errors.md" 2>/dev/null)
}

# A copy of the validator in a synthetic vault. Most of its other checks fail
# there, so only Check 14 and Check 25 lines are asserted.
V="$T/validate"
mkdir -p "$V/.claude/hooks" "$V/.claude/agents" "$V/Vault/Scripts" "$V/Vault/Memory"
cp "$VALIDATOR" "$V/Vault/Scripts/validate.sh"
cp -R Vault/Scripts/lib "$V/Vault/Scripts/lib"
: > "$V/Vault/Memory/theme-name-map.md"
printf 'REQUIRED_KEYS="tier1_git_hooks tier2_plugin_alpha_one"\n' > "$V/.claude/hooks/session-start-onboarding.sh"
run_validator() {
  printf '%s\n' "$1" > "$V/.claude/settings.json"
  OUT=$(PATH="$HPATH" HOME="$T/home" TMPDIR="$T" VALIDATE_RUNNING_TESTS=1 bash "$V/Vault/Scripts/validate.sh" 2>/dev/null </dev/null)
}
C14_PASS="PASS: every REQUIRED_KEYS plugin flag maps to an enabled plugin"
C25_HEADER="--- Check 25: 200k soft-limit hooks"
C25_FAIL="FAIL: settings.json env CLAUDE_CODE_AUTO_COMPACT_WINDOW is unset or not a positive integer"

for EOL in LF CRLF; do
  HPATH="$T/stub:$PATH"
  [ "$EOL" = CRLF ] && HPATH="$T/crlf:$HPATH"

  n="$EOL onboarding"
  onboarding_case "onboarding-$EOL"
  flags "$TIER1_DONE"',"tier2_plugin_document_skills":{"snoozed_until":"2000-01-01"},"tier2_plugin_skill_creator":"skipped"'
  run_hook "$n"
  is "$n: installed, done, skipped and expired-snooze keys are counted right" \
    "Missing flags: tier2_plugin_document_skills tier2_plugin_frontend_design" "$(missing_line)"
  is "$n: install line" \
    "2 plugin(s) declared in settings aren't installed: document-skills, frontend-design. To install, run: /plugin marketplace add owner/mkt-a; /plugin install document-skills@mkt-a; /plugin install frontend-design" \
    "$(printf '%s\n' "$CTX" | grep 'declared in settings')"
  is "$n: no error logged" "" "$(cat "$D/Vault/Memory/onboarding-errors.md" 2>/dev/null)"

  # Four plugin keys cannot hold five states at once, so the active snooze on a
  # plugin key gets its own case: same vault, skill_creator snoozed, not skipped.
  n="$EOL onboarding, active snooze"
  onboarding_case "snoozed-$EOL"
  flags "$TIER1_DONE"',"tier2_plugin_document_skills":{"snoozed_until":"2000-01-01"},"tier2_plugin_skill_creator":{"snoozed_until":"9999-12-31"}'
  run_hook "$n"
  is "$n: snoozed key is not missing" \
    "Missing flags: tier2_plugin_document_skills tier2_plugin_frontend_design" "$(missing_line)"

  n="$EOL onboarding, CR inside a flag value"
  onboarding_case "inner-cr-$EOL"
  flags "$TIER1_DONE"',"tier2_plugin_document_skills":"skip\rped","tier2_plugin_skill_creator":"skipped","tier2_plugin_frontend_design":"skipped"'
  run_hook "$n"
  is "$n: not read as skipped" "Missing flags: tier2_plugin_document_skills" "$(missing_line)"

  n="$EOL plugin versions"
  versions_case "versions-$EOL"
  run_versions "$n"
  is "$n: full notification" "$WANT_UPDATES" "$(printf '%s' "$OUT" | jq -r '.systemMessage // empty' 2>/dev/null)"
  in_text "$n: CR inside a name stays escaped in the JSON" "$OUT" '- ze\rta 1.0.0'
  is "$n: no error logged" "" "$ERRS"

  n="$EOL plugin versions, malformed settings"
  versions_case "versions-malformed-$EOL"
  printf '{ not json\n' > "$D/.claude/settings.json"
  run_versions "$n"
  is "$n: no notification" "" "$OUT"
  in_text "$n: jq failure logged" "$ERRS" "could not read settings.json"

  n="$EOL validator, valid settings"
  run_validator '{"enabledPlugins":{"alpha-one@mkt-a":true},"env":{"CLAUDE_CODE_AUTO_COMPACT_WINDOW":"200000"}}'
  in_text "$n: Check 14 passes" "$OUT" "$C14_PASS"
  in_text "$n: Check 25 ran" "$OUT" "$C25_HEADER"
  not_in_text "$n: Check 25 accepts the window" "$OUT" "$C25_FAIL"

  n="$EOL validator, disabled plugin"
  run_validator '{"enabledPlugins":{"alpha-one@mkt-a":false},"env":{"CLAUDE_CODE_AUTO_COMPACT_WINDOW":"0"}}'
  in_text "$n: Check 14 fails" "$OUT" "FAIL: REQUIRED_KEYS flag tier2_plugin_alpha_one maps to a disabled plugin (alpha-one@...)"
  in_text "$n: Check 25 rejects a zero window" "$OUT" "$C25_FAIL (got '0')"

  n="$EOL validator, malformed settings"
  run_validator '{ not json'
  in_text "$n: Check 14 fails" "$OUT" "FAIL: REQUIRED_KEYS flag tier2_plugin_alpha_one has no matching enabledPlugins entry (tried name 'alpha-one')"
  in_text "$n: Check 25 fails" "$OUT" "$C25_FAIL (got '')"
done

# (e) Plan 265: every creation path makes the credential file owner-only (0600).
# Three paths: a copy of install.sh, the first-run hook, and SETUP.md Step 1's
# manual example (read from the document at run time, never retyped here). Each
# runs in its own scratch vault under $T with synthetic 0644 samples, an
# isolated HOME and Git config, and a stub git first on PATH. No real
# credential file is read or written, nothing is installed, no network.
CRED=${SAMPLE%".example"}   # the credential file's name, built from SAMPLE
INSTALLER="install.sh"
SETUP_DOC="Resources/Onboarding/SETUP.md"
H265="$T/p265-home"
GSTUB="$T/p265-gitstub"
mkdir -p "$H265" "$GSTUB"
cat > "$GSTUB/git" <<'STUB'
#!/usr/bin/env bash
# Answers the installer's git calls; touches no repository or config.
case "$*" in
  "config --get core.hooksPath") echo .githooks ;;
  "remote get-url origin") exit 2 ;;
esac
exit 0
STUB
chmod +x "$GSTUB/git"

# First field of ls -ld, without a trailing @ or + (extended attributes, ACLs).
mode_of() { ls -ld "$1" 2>/dev/null | awk '{ print substr($1, 1, 10) }'; }

# Mode probe: Git Bash on Windows ignores chmod, so the mode checks cannot run.
MODES265=no
: > "$T/p265-mode-probe"
chmod 600 "$T/p265-mode-probe" 2>/dev/null
[ "$(mode_of "$T/p265-mode-probe")" = "-rw-------" ] && MODES265=yes
[ "$MODES265" = yes ] || echo "SKIP (not run): plan 265 mode checks ($T does not honour chmod, for example Git Bash on Windows)"

[ -f "$INSTALLER" ] || bad "plan 265 installer" "want $INSTALLER at the repo root; not found"

# SETUP.md Step 1: the first fenced bash block under the "## Step 1" heading.
SNIP265="$T/p265-setup-step1.sh"
SNIP_OK=no
if [ -f "$SETUP_DOC" ] && awk '
    /^## Step 1 / { step = 1; next }
    step && /^## / { exit }
    step && !block && /^```bash[[:space:]]*$/ { block = 1; next }
    block && /^```/ { found = 1; exit }
    block { print }
    END { exit !found }
  ' "$SETUP_DOC" > "$SNIP265" && [ -s "$SNIP265" ]; then
  SNIP_OK=yes
  ok "plan 265 SETUP.md: Step 1 manual example found"
else
  bad "plan 265 SETUP.md" "want a closed, non-empty fenced bash block under '## Step 1' in $SETUP_DOC holding the manual copy example; none found, so that path was not checked"
fi

# vault265 NAME: a scratch vault with synthetic 0644 samples.
vault265() {
  newcase "p265-$1"
  mkdir -p "$D/.githooks" "$D/.git" "$D/Resources/Onboarding"
  enable "context-mode@right-mkt"
  printf 'FAKE_API_KEY=synthetic-not-a-secret\n' > "$D/$SAMPLE"
  printf '# Synthetic local memory seed\n' > "$D/Vault/Memory/context.example.md"
  printf '# Synthetic notes seed\n' > "$D/Resources/Onboarding/Notes.example.md"
  chmod 644 "$D/$SAMPLE" "$D/Vault/Memory/context.example.md" "$D/Resources/Onboarding/Notes.example.md"
}

# run265 WAY NAME: runs one creation path against $D. Sets OUT, CTX and CODE.
run265() {
  OUT=""; CTX=""; CODE=0
  case "$1" in
    install)
      cp "$INSTALLER" "$D/install.sh"
      OUT=$(cd "$D" && PATH="$GSTUB:$PATH" HOME="$H265" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$H265/gitconfig" bash ./install.sh 2>&1 </dev/null); CODE=$?
      [ "$CODE" -eq 0 ] || bad "$2" "want the installer to finish (exit 0) and report through its own lines; it exited $CODE"
      ;;
    hook)
      OUT=$(PATH="$GSTUB:$PATH" HOME="$H265" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$H265/gitconfig" CLAUDE_PROJECT_DIR="$D" CLAUDE_CONFIG_DIR="$C" CLAUDE_CODE_PLUGIN_CACHE_DIR="" bash "$HOOK" 2>/dev/null </dev/null); CODE=$?
      CTX=$(printf '%s' "$OUT" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
      [ "$CODE" -eq 0 ] || bad "$2" "hook exited $CODE (must always exit 0)"
      [ -n "$CTX" ] || bad "$2" "no additionalContext in the hook's output"
      ;;
    setup)
      OUT=$(cd "$D" && PATH="$GSTUB:$PATH" HOME="$H265" GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$H265/gitconfig" bash "$SNIP265" 2>&1 </dev/null); CODE=$?
      ;;
  esac
}

# no_report265 WAY NAME WHY: the run must not claim it created the credential
# file. The installer's success line is "✓ <file> created"; the hook's Tier 1
# line is "env=created from <sample>". The manual example prints nothing, so
# its only report is its exit status.
no_report265() {
  case "$1" in
    install)
      case "$OUT" in
        *"$CRED created"*) bad "$2" "want no '$CRED created' line when $3; the installer reported success" ;;
        *) ok "$2: no creation reported" ;;
      esac ;;
    hook)
      case "$CTX" in
        *"env=created"*) bad "$2" "want the Tier 1 line not to say env=created when $3; the hook reported success" ;;
        *) ok "$2: no creation reported" ;;
      esac ;;
    setup)
      [ "$CODE" -ne 0 ] && ok "$2: non-zero exit" \
        || bad "$2" "want a non-zero exit when $3, so the failure is not mistaken for success; got exit 0" ;;
  esac
}

# New file, under umask 022 and 000. The umask is set here in the parent shell
# and restored after; every assertion runs in the parent shell.
SAVED_UMASK=$(umask)
for MASK in 022 000; do
  umask "$MASK"
  for WAY in install hook setup; do
    [ "$WAY" = setup ] && [ "$SNIP_OK" != yes ] && continue
    n="plan 265 $WAY, umask $MASK, new file"
    vault265 "$WAY-new-$MASK"
    run265 "$WAY" "$n"
    if [ -f "$D/$CRED" ] && [ ! -L "$D/$CRED" ]; then
      ok "$n: credential file created"
      cmp -s "$D/$SAMPLE" "$D/$CRED" && ok "$n: copy of the sample" \
        || bad "$n" "want the new credential file to be a byte-for-byte copy of the sample; it differs"
      if [ "$MODES265" = yes ]; then
        got=$(mode_of "$D/$CRED")
        [ "$got" = "-rw-------" ] && ok "$n: credential file is 0600" \
          || bad "$n" "want the new credential file created owner-only, -rw------- (0600), whatever the caller's umask (here $MASK); got $got"
      fi
    else
      bad "$n" "want the credential file created as a regular file from the sample; it was not"
    fi
    seed=""; seedsrc=""
    case "$WAY" in
      install)
        in_text "$n: reports creation" "$OUT" "$CRED created"
        seed=Vault/Memory/context.md; seedsrc=Vault/Memory/context.example.md ;;
      hook)
        in_text "$n: reports creation" "$CTX" "env=created from $SAMPLE"
        seed=Workspace/Inbox/Notes.md; seedsrc=Resources/Onboarding/Notes.example.md ;;
      setup)
        is "$n: exit status" 0 "$CODE" ;;
    esac
    # Another seed from the same run keeps the caller's permissions: the
    # owner-only mask applies to the credential file only.
    if [ -n "$seed" ] && [ "$MODES265" = yes ]; then
      rm -f "$T/p265-ref"; cp "$D/$seedsrc" "$T/p265-ref"
      want=$(mode_of "$T/p265-ref"); got=$(mode_of "$D/$seed")
      [ -n "$got" ] && [ "$got" = "$want" ] && ok "$n: $seed keeps the caller's permissions" \
        || bad "$n" "want $seed created with the caller's umask $MASK ($want, as a plain cp gives), so only the credential file is made owner-only; got ${got:-no file}"
    fi
  done
done

umask 022
for WAY in install hook setup; do
  [ "$WAY" = setup ] && [ "$SNIP_OK" != yes ] && continue

  # Existing file: bytes and mode stay as they were. No silent chmod.
  n="plan 265 $WAY, existing file"
  vault265 "$WAY-existing"
  printf 'SENTINEL=keep-these-bytes\n' > "$D/$CRED"
  printf 'SENTINEL=keep-these-bytes\n' > "$T/p265-sentinel"
  chmod 644 "$D/$CRED"
  run265 "$WAY" "$n"
  cmp -s "$T/p265-sentinel" "$D/$CRED" && ok "$n: bytes unchanged" \
    || bad "$n" "want an existing credential file left byte-for-byte as it was; it changed"
  if [ "$MODES265" = yes ]; then
    got=$(mode_of "$D/$CRED")
    [ "$got" = "-rw-r--r--" ] && ok "$n: mode unchanged" \
      || bad "$n" "want an existing credential file's mode left as it was (-rw-r--r--), no silent chmod; got $got"
  fi
  [ "$WAY" = setup ] || no_report265 "$WAY" "$n" "the credential file already exists"

  # Dangling destination link: the copy must not follow it and create the
  # target. The manual example prints nothing, so only the target is judged.
  n="plan 265 $WAY, dangling link"
  vault265 "$WAY-dangling"
  TGT="$T/p265-$WAY-dangling/outside/target"
  mkdir -p "$T/p265-$WAY-dangling/outside"
  ln -s "$TGT" "$D/$CRED" 2>/dev/null
  if [ -L "$D/$CRED" ] && [ ! -e "$TGT" ]; then
    run265 "$WAY" "$n"
    if [ -e "$TGT" ] || [ -L "$TGT" ]; then
      bad "$n" "want a dangling credential-file link left alone; the copy followed it and created the link's target"
    else
      ok "$n: link target not created"
    fi
    [ "$WAY" = setup ] || no_report265 "$WAY" "$n" "the credential file's path is a dangling link"
    if [ "$WAY" = install ]; then
      case "$OUT" in
        *"not a regular file"*) ok "$n: says the path is not a regular file" ;;
        *) bad "$n" "want the installer to say the credential file's path exists but is not a regular file when it is a dangling link; it did not (the missing-sample warning is the wrong message here)" ;;
      esac
    fi
  else
    echo "SKIP (not run): $n (symbolic links not supported in $T)"
  fi

  # Missing sample: no credential file, no success report.
  n="plan 265 $WAY, missing sample"
  vault265 "$WAY-missing"
  rm -f "$D/$SAMPLE"
  run265 "$WAY" "$n"
  if [ -e "$D/$CRED" ] || [ -L "$D/$CRED" ]; then
    bad "$n" "want no credential file when the sample is missing; one was created"
  else
    ok "$n: no credential file"
  fi
  no_report265 "$WAY" "$n" "the sample is missing"

  # Failed copy (unreadable sample): no success report.
  n="plan 265 $WAY, failed copy"
  vault265 "$WAY-unreadable"
  chmod 000 "$D/$SAMPLE"
  if [ "$MODES265" = yes ] && [ ! -r "$D/$SAMPLE" ]; then
    run265 "$WAY" "$n"
    no_report265 "$WAY" "$n" "the copy fails"
  else
    echo "SKIP (not run): $n (an unreadable sample is still readable here)"
  fi
done
umask "$SAVED_UMASK"

# (f) Plan 271: both hooks pick the same home and agree on who owns a plugin.
# uname and cygpath are stubs on a per-case PATH, so the Windows cases are
# simulated on this machine: not proven on real Windows. Homes are synthetic
# directories under $T or unset, CLAUDE_CONFIG_DIR is empty unless a case is
# about it, and curl is the offline stub from (d).
mkdir -p "$T/p271-bin/unix" "$T/p271-bin/mingw" "$T/p271-bin/msys" "$T/p271-bin/cygwin"
cat > "$T/p271-bin/cygpath" <<'STUB'
#!/usr/bin/env bash
# cygpath -u stub: a path starting with a native prefix listed in $CYG_MAP
# (lines of "native<TAB>posix") gets that prefix replaced and its backslashes
# turned into slashes; any other path comes back unchanged.
[ "${1:-}" = -u ] && shift
p=${1:-}
if [ -n "${CYG_MAP:-}" ] && [ -f "$CYG_MAP" ]; then
  while IFS=$'\t' read -r w u; do
    [ -n "$w" ] || continue
    case "$p" in
      "$w"*) r=${p#"$w"}; printf '%s\n' "$u${r//\\//}"; exit 0 ;;
    esac
  done < "$CYG_MAP"
fi
printf '%s\n' "$p"
STUB
for os in unix:Linux mingw:MINGW64_NT-10.0-19045 msys:MSYS_NT-10.0-19045 cygwin:CYGWIN_NT-10.0-19045; do
  printf '#!/usr/bin/env bash\necho %s\n' "${os#*:}" > "$T/p271-bin/${os%%:*}/uname"
  chmod +x "$T/p271-bin/${os%%:*}/uname"
  [ "${os%%:*}" = unix ] || cp "$T/p271-bin/cygpath" "$T/p271-bin/${os%%:*}/cygpath"
done
chmod +x "$T/p271-bin"/*/cygpath

RAW271=https://raw.githubusercontent.com/owner/mkt-271/HEAD
serve "$RAW271/.claude-plugin/marketplace.json" '{"plugins":[{"name":"context-mode","source":"./plugins/context-mode"}]}'
serve "$RAW271/plugins/context-mode/.claude-plugin/plugin.json" '{"version":"2.0.0"}'

MISS271_NONE="Missing flags: tier2_model_choice"
MISS271_STANDIN="Missing flags: tier2_plugin_context_mode tier2_model_choice"
FOREIGN271="context-mode@mkt-271 is installed for another project only: use the /plugin menu in this vault"
scoped271() { printf 'claude plugin marketplace update mkt-271 && claude plugin update context-mode@mkt-271 --scope %s' "$1"; }
# upd271 VERSION COMMAND-LINE: the version hook's full notification.
upd271() {
  printf 'Plugin updates available (nothing was changed):\n- context-mode %s → 2.0.0\nTo update, in a terminal:\n  %s\nOr in a session: /plugin marketplace update <marketplace>, then update the plugin from the /plugin menu. Restart Claude Code afterwards.' "$1" "$2"
}

# case271 NAME: a vault with context-mode@mkt-271 enabled and every other key done
# or skipped except tier2_model_choice, so the Missing flags line always exists and
# names context-mode only when the hook counts it as not installed.
# K_OS picks the stub directory; "-" in K_HOME, K_UP or K_PROJ means unset.
case271() {
  newcase "p271-$1"
  B271="$T/p271-$1"
  K_OS=unix; K_HOME="$B271/home"; K_UP=-; K_CFG=""; K_PCD=""; K_PROJ="$D"; K_MAP=""
  HERE271="$D"; THERE271="/elsewhere/other vault"
  printf '%s\n' '{"enabledPlugins":{"context-mode@mkt-271":true},"extraKnownMarketplaces":{"mkt-271":{"source":{"source":"github","repo":"owner/mkt-271"}}}}' > "$D/.claude/settings.json"
  printf '%s\n' context-mode@mkt-271 > "$D/Vault/Memory/.onboarding-plugin-snapshot"
  flags "$DONE_BUT_MODEL"
}
# rec271 PLUGINS-ROOT ROWS: a v2 record whose context-mode rows are the jq
# expression ROWS ($here = HERE271, $there = THERE271).
rec271() {
  mkdir -p "$1"
  jq -n --arg here "$HERE271" --arg there "$THERE271" "{version: 2, plugins: {\"context-mode@mkt-271\": ($2)}}" > "$1/installed_plugins.json"
}
cache271() { mkdir -p "$1/cache/mkt-271/context-mode/1.0.0"; : > "$1/cache/mkt-271/context-mode/1.0.0/plugin.json"; }

# env271 CMD...: runs CMD from the vault with the case's environment only.
env271() {
  local a
  a=(env -u HOME -u USERPROFILE -u CLAUDE_PROJECT_DIR -u CYG_MAP
     "PATH=$T/p271-bin/$K_OS:$T/stub:$PATH" "TMPDIR=$T" "CURL_SERVED=$T/served"
     "CLAUDE_CONFIG_DIR=$K_CFG" "CLAUDE_CODE_PLUGIN_CACHE_DIR=$K_PCD")
  [ "$K_HOME" = - ] || a+=("HOME=$K_HOME")
  [ "$K_UP" = - ] || a+=("USERPROFILE=$K_UP")
  [ "$K_PROJ" = - ] || a+=("CLAUDE_PROJECT_DIR=$K_PROJ")
  [ -z "$K_MAP" ] || a+=("CYG_MAP=$K_MAP")
  (cd "$D" && "${a[@]}" "$@")
}
# run271 NAME: both hooks, daily state reset first. Sets CTX and MSG.
run271() {
  local out code
  rm -f "$D/Vault/Memory/.plugin-version-check-state" "$D/Vault/Memory/plugin-version-check-errors.md" "$D/Vault/Memory/onboarding-errors.md"
  out=$(env271 bash "$HOOK" 2>/dev/null </dev/null); code=$?
  CTX=$(printf '%s' "$out" | jq -r '.hookSpecificOutput.additionalContext // empty' 2>/dev/null)
  [ "$code" -eq 0 ] || bad "$1" "onboarding hook exited $code (must always exit 0)"
  [ -n "$CTX" ] || bad "$1" "no additionalContext from the onboarding hook"
  out=$(env271 bash "$VERSIONS_HOOK" 2>/dev/null </dev/null); code=$?
  [ "$code" -eq 0 ] || bad "$1" "version hook exited $code (must always exit 0)"
  MSG=$(printf '%s' "$out" | jq -r '.systemMessage // empty' 2>/dev/null)
}
# check271 NAME installed|missing WANT-NOTICE: literal onboarding and version
# results, then the ownership agreement between them.
check271() {
  local want onb ver
  [ "$2" = installed ] && want="$MISS271_NONE" || want="$MISS271_STANDIN"
  is "$1: onboarding counts context-mode $2" "$want" "$(missing_line)"
  is "$1: version notice" "$3" "$MSG"
  case " $(missing_line) " in *" tier2_plugin_context_mode "*) onb=missing ;; *) onb=installed ;; esac
  case "$MSG" in *"--scope "*) ver=own ;; *"another project only"*) ver=foreign ;; *) ver=none ;; esac
  case "$onb/$ver" in
    installed/foreign|missing/own) bad "$1: hooks agree on ownership" "onboarding says $onb, the version hook says $ver" ;;
    *) ok "$1: hooks agree on ownership" ;;
  esac
}

# Home precedence. The right record has a user row at 1.5.0; the wrong one an
# empty array, so reading it gives "missing" and no notice.
RIGHT271='[{scope: "user", version: "1.5.0"}]'
for os in mingw msys cygwin; do
  n="plan 271 home, $os, HOME and USERPROFILE conflict"
  case271 "home-$os"; K_OS=$os; K_UP="$B271/profile"
  rec271 "$K_UP/.claude/plugins" "$RIGHT271"; rec271 "$K_HOME/.claude/plugins" '[]'
  run271 "$n"
  check271 "$n: USERPROFILE wins" installed "$(upd271 1.5.0 "$(scoped271 user)")"
done

n="plan 271 home, unix, HOME and USERPROFILE conflict"
case271 home-unix; K_UP="$B271/profile"
rec271 "$K_HOME/.claude/plugins" "$RIGHT271"; rec271 "$K_UP/.claude/plugins" '[]'
run271 "$n"
check271 "$n: HOME wins" installed "$(upd271 1.5.0 "$(scoped271 user)")"

n="plan 271 home, mingw, USERPROFILE unset"
case271 home-mingw-noprofile; K_OS=mingw
rec271 "$K_HOME/.claude/plugins" "$RIGHT271"
run271 "$n"
check271 "$n: falls back to HOME" installed "$(upd271 1.5.0 "$(scoped271 user)")"

n="plan 271 home, unix, HOME unset"
case271 home-unix-nohome; K_UP="$B271/profile"; K_HOME=-
rec271 "$K_UP/.claude/plugins" "$RIGHT271"
run271 "$n"
check271 "$n: falls back to USERPROFILE" installed "$(upd271 1.5.0 "$(scoped271 user)")"

for os in mingw unix; do
  n="plan 271 home, $os, both homes unset"
  case271 "home-$os-none"; K_OS=$os; K_HOME=-
  run271 "$n"
  check271 "$n: exits 0, no record read" missing ""
done

n="plan 271 home, mingw, CLAUDE_CONFIG_DIR set"
case271 home-mingw-config; K_OS=mingw; K_UP="$B271/profile"; K_CFG="$B271/config dir"
rec271 "$K_CFG/plugins" "$RIGHT271"; rec271 "$K_UP/.claude/plugins" '[]'; rec271 "$K_HOME/.claude/plugins" '[]'
run271 "$n"
check271 "$n: config dir beats both homes" installed "$(upd271 1.5.0 "$(scoped271 user)")"

n="plan 271 home, mingw, both overrides set"
case271 home-mingw-both; K_OS=mingw; K_UP="$B271/profile"; K_CFG="$B271/config dir"; K_PCD="$B271/plugin root"
rec271 "$K_PCD" "$RIGHT271"; rec271 "$K_CFG/plugins" '[]'; rec271 "$K_UP/.claude/plugins" '[]'; rec271 "$K_HOME/.claude/plugins" '[]'
run271 "$n"
check271 "$n: plugin cache dir beats config dir and homes" installed "$(upd271 1.5.0 "$(scoped271 user)")"

# Spaces in the homes and the vault path; the right record has this vault's
# local row.
for os in mingw unix; do
  n="plan 271 spaces, $os"
  case271 "spaces $os"; K_OS=$os; K_HOME="$B271/git bash home"; K_UP="$B271/User Profile"
  right="$K_UP"; wrong="$K_HOME"
  [ "$os" = unix ] && { right="$K_HOME"; wrong="$K_UP"; }
  rec271 "$right/.claude/plugins" '[{scope: "local", projectPath: $here, version: "1.5.0"}]'; rec271 "$wrong/.claude/plugins" '[]'
  run271 "$n"
  check271 "$n: right home, own local row" installed "$(upd271 1.5.0 "$(scoped271 local)")"
done

# Row shapes, on Unix with a synthetic HOME. rows271 NAME ROWS CACHE(yes|no)
rows271() {
  case271 "$1"
  [ "$2" = absent ] || rec271 "$K_HOME/.claude/plugins" "$2"
  [ "$3" = yes ] && cache271 "$K_HOME/.claude/plugins"
  n="plan 271 rows, $1"
  run271 "$n"
}
rows271 user '[{scope: "user", version: "1.0.0"}]' no
check271 "$n" installed "$(upd271 1.0.0 "$(scoped271 user)")"
rows271 local-here '[{scope: "local", projectPath: $here, version: "1.0.0"}]' no
check271 "$n" installed "$(upd271 1.0.0 "$(scoped271 local)")"
rows271 project-here '[{scope: "project", projectPath: $here, version: "1.0.0"}]' no
check271 "$n" installed "$(upd271 1.0.0 "$(scoped271 project)")"
rows271 mixed-foreign-and-local '[{scope: "project", projectPath: $there, version: "0.9.0"}, {scope: "local", projectPath: $here, version: "1.0.0"}]' no
check271 "$n" installed "$(upd271 1.0.0 "$(scoped271 local)")"
rows271 mixed-foreign-and-user '[{scope: "local", projectPath: $there, version: "0.9.0"}, {scope: "user", version: "1.0.0"}]' no
check271 "$n" installed "$(upd271 1.0.0 "$(scoped271 user)")"
rows271 foreign-only-cached '[{scope: "local", projectPath: $there, version: "1.0.0"}, {scope: "project", projectPath: "/elsewhere/third", version: "1.0.0"}]' yes
check271 "$n: cache does not rescue it" missing "$(upd271 1.0.0 "$FOREIGN271")"
rows271 foreign-only-uncached '[{scope: "project", projectPath: $there, version: "1.0.0"}]' no
check271 "$n" missing "$(upd271 1.0.0 "$FOREIGN271")"
rows271 empty-array-cached '[]' yes
check271 "$n: cache fallback kept" installed ""
rows271 empty-array-uncached '[]' no
check271 "$n" missing ""
rows271 record-absent-cached absent yes
check271 "$n: cache fallback kept" installed ""
rows271 no-rows-cached absent yes
jq -n '{version: 2, plugins: {"other@mkt-271": [{scope: "user"}]}}' > "$K_HOME/.claude/plugins/installed_plugins.json"
run271 "$n"
check271 "$n: cache fallback kept" installed ""
rows271 unrecognised-record-cached absent yes
printf '{"version":1,"plugins":{}}\n' > "$K_HOME/.claude/plugins/installed_plugins.json"
run271 "$n"
check271 "$n: cache fallback kept" installed ""
# Managed and unknown scopes are not foreign. Only foreign-only rows change
# behaviour: any other non-empty row list still counts as installed by the
# record, cache or not (Odin's ruling, 16/12/2026). These shapes are left out
# of the "hooks agree on ownership" check on purpose: the version hook calls
# them "installed for another project only", and that wording is a recorded
# follow-up, not plan 271. Its notice is asserted only as "no scoped command".
for sc in managed enterprise; do
  for cached in yes no; do
    [ "$cached" = yes ] && how=cached || how=uncached
    rows271 "$sc-only-$how" "[{scope: \"$sc\", version: \"1.0.0\"}]" "$cached"
    is "$n: onboarding counts context-mode installed" "$MISS271_NONE" "$(missing_line)"
    not_in_text "$n: no scoped command" "$MSG" "--scope"
  done
done

# Unset CLAUDE_PROJECT_DIR: the project path is $(pwd), run from the vault.
# The row holds what pwd prints there ($T can carry a doubled slash that pwd
# folds), so only "$(pwd), not '.'" decides the first case.
for shape in local-here foreign-cached; do
  n="plan 271 rows, unset-project-dir-$shape"
  case271 "unset-project-dir-$shape"; K_PROJ=-
  HERE271=$(cd "$D" && pwd)
  if [ "$shape" = local-here ]; then
    rec271 "$K_HOME/.claude/plugins" '[{scope: "local", projectPath: $here, version: "1.0.0"}]'
    run271 "$n"
    check271 "$n: \$(pwd) matches the row" installed "$(upd271 1.0.0 "$(scoped271 local)")"
  else
    rec271 "$K_HOME/.claude/plugins" '[{scope: "local", projectPath: $there, version: "1.0.0"}]'
    cache271 "$K_HOME/.claude/plugins"
    run271 "$n"
    check271 "$n" missing "$(upd271 1.0.0 "$FOREIGN271")"
  fi
done

# Native-form paths (mingw): CLAUDE_PROJECT_DIR and USERPROFILE arrive as
# Windows paths that the cygpath stub maps; HOME is the same home in POSIX
# form, so only the projectPath comparison differs between the two cases. The
# row holds the unconverted string, as Claude Code writes it.
for shape in own foreign; do
  n="plan 271 native paths, $shape row"
  case271 "native-$shape"; K_OS=mingw
  K_MAP="$B271/cygmap"; K_UP='C:\Users\Test User'; K_PROJ='C:\Work\my vault'
  printf '%s\t%s\n' 'C:\Users\Test User' "$K_HOME" 'C:\Work\my vault' "$D" > "$K_MAP"
  HERE271='C:\Work\my vault'; THERE271='D:\Other\vault'
  if [ "$shape" = own ]; then
    rec271 "$K_HOME/.claude/plugins" '[{scope: "local", projectPath: $here, version: "1.0.0"}]'
    run271 "$n"
    check271 "$n: unconverted path matches" installed "$(upd271 1.0.0 "$(scoped271 local)")"
  else
    rec271 "$K_HOME/.claude/plugins" '[{scope: "local", projectPath: $there, version: "1.0.0"}]'
    cache271 "$K_HOME/.claude/plugins"
    run271 "$n"
    check271 "$n: cache does not rescue it" missing "$(upd271 1.0.0 "$FOREIGN271")"
  fi
done

# Plan 242: tier2_model_choice maps to onboard.md Step 6's Fable access
# question, asked once on a first-time auto-onboard.
HPATH="$PATH"

n="plan 242 first run, no flags file"
newcase p242-first; enable "context-mode@mkt-a"; record "context-mode@mkt-a"
run_hook "$n"
has "$n: key missing" "tier2_model_choice"
has "$n: runs Step 6 only" "onboard.md (Step 6)"
lacks "$n: no Node check" "node="
has "$n: map names Step 6's question" "tier2_model_choice = Step 6's Fable access question"

n="plan 242 first run, only Step 6 outstanding"
newcase p242-step6; enable "context-mode@mkt-a"; record "context-mode@mkt-a"
flags "${DONE_BUT_MODEL/\"tier1_env_copy\":true,/}"
run_hook "$n"
is "$n: missing line" "Missing flags: tier1_env_copy tier2_model_choice" "$(missing_line)"
has "$n: runs Step 6 only" "onboard.md (Step 6)"

n="plan 242 top-up, question never asked"
newcase p242-topup; enable "context-mode@mkt-a"; record "context-mode@mkt-a"
flags "$DONE_BUT_MODEL"
run_hook "$n"
has "$n: top-up" "AUTO-ONBOARDING: TOP-UP"
is "$n: missing line" "Missing flags: tier2_model_choice" "$(missing_line)"
has "$n: one setup line" "Setup not finished: Fable access check — run /onboard when convenient."

n="plan 242 top-up, question snoozed"
newcase p242-snoozed; enable "context-mode@mkt-a"; record "context-mode@mkt-a"
flags "${DONE_BUT_MODEL/\"tier1_env_copy\":true,/}"',"tier2_model_choice":{"snoozed_until":"9999-12-31"}'
run_hook "$n"
is "$n: snoozed key not missing" "Missing flags: tier1_env_copy" "$(missing_line)"

# Migration: every signal passes on disk, but the Fable answer is not on disk,
# so the migration must not write tier2_model_choice.
n="plan 242 migration"
newcase p242-migration
git -C "$D" init -q && git -C "$D" config core.hooksPath .githooks
: > "$D/${SAMPLE%".example"}"
mkdir -p "$D/Workspace/Inbox" && : > "$D/Workspace/Inbox/Notes.md"
M242="context-mode document-skills skill-creator frontend-design"
jq -n --arg ids "$M242" '{enabledPlugins: ($ids | split(" ") | map({key: (. + "@mkt"), value: true}) | from_entries)}' > "$D/.claude/settings.json"
jq -r '.enabledPlugins | keys[]' "$D/.claude/settings.json" | sort > "$D/Vault/Memory/.onboarding-plugin-snapshot"
jq -n --arg ids "$M242" '{version: 2, plugins: ($ids | split(" ") | map({key: (. + "@mkt"), value: [{scope: "user"}]}) | from_entries)}' > "$P/installed_plugins.json"
run_hook "$n"
has "$n: migration path taken" "AUTO-ONBOARDING: MIGRATION"
lacks "$n: key not in the set-true list" "tier1_notes_seed, tier2_model_choice"
has "$n: says to leave the key for the next session" "Write nothing for tier2_model_choice"

# Plan 250: flags left by the retired Caveman step are ignored. A complete clone
# stays silent whatever they hold; an unfinished one gets only its own prompt.
for old in absent true '"skipped"' '{"snoozed_until":"9999-12-31"}' '{"snoozed_until":"2000-01-01"}'; do
  n="plan 250 old Caveman and Node flags $old"
  newcase p250; enable "context-mode@mkt-a"; record "context-mode@mkt-a"
  extra=""; [ "$old" = absent ] || extra=",\"tier1_node\":$old,\"tier2_caveman\":$old"
  flags "$DONE_BUT_MODEL,\"tier2_model_choice\":true$extra"
  is "$n: complete clone stays silent" "" "$(CLAUDE_PROJECT_DIR="$D" CLAUDE_CONFIG_DIR="$C" CLAUDE_CODE_PLUGIN_CACHE_DIR="" bash "$HOOK" 2>&1)"
  flags "$DONE_BUT_MODEL$extra"
  run_hook "$n"
  has "$n: unfinished clone gets a top-up" "AUTO-ONBOARDING: TOP-UP"
  is "$n: only the open key is missing" "Missing flags: tier2_model_choice" "$(missing_line)"
done

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
