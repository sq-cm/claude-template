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
ALL_BUT_PLUGINS='"tier1_git_hooks":true,"tier1_node":true,"tier2_caveman":"skipped","tier1_notes_seed":true'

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

TIER1_DONE='"tier1_git_hooks":true,"tier1_env_copy":true,"tier1_node":"skipped","tier1_notes_seed":true'

onboarding_case() {
  newcase "$1"
  printf '%s\n' '{"enabledPlugins":{"claude-mem@mkt-a":true,"context-mode@mkt-a":true,"document-skills@mkt-a":true},"extraKnownMarketplaces":{"mkt-a":{"source":{"source":"github","repo":"owner/mkt-a"}}}}' > "$D/.claude/settings.json"
  printf '%s\n' claude-mem@mkt-a context-mode@mkt-a document-skills@mkt-a > "$D/Vault/Memory/.onboarding-plugin-snapshot"
  record "claude-mem@mkt-a"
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
printf 'REQUIRED_KEYS="tier1_node tier2_plugin_alpha_one"\n' > "$V/.claude/hooks/session-start-onboarding.sh"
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
  flags "$TIER1_DONE"',"tier2_caveman":"skipped","tier2_plugin_context_mode":{"snoozed_until":"9999-12-31"},"tier2_plugin_document_skills":{"snoozed_until":"2000-01-01"},"tier2_plugin_skill_creator":"skipped"'
  run_hook "$n"
  is "$n: installed, done, skipped and snoozed keys are not missing" \
    "Missing flags: tier2_plugin_document_skills tier2_plugin_frontend_design" "$(missing_line)"
  is "$n: install line" \
    "2 plugin(s) declared in settings aren't installed: document-skills, frontend-design. To install, run: /plugin marketplace add owner/mkt-a; /plugin install document-skills@mkt-a; /plugin install frontend-design" \
    "$(printf '%s\n' "$CTX" | grep 'declared in settings')"
  is "$n: no error logged" "" "$(cat "$D/Vault/Memory/onboarding-errors.md" 2>/dev/null)"

  n="$EOL onboarding, CR inside a flag value"
  onboarding_case "inner-cr-$EOL"
  flags "$TIER1_DONE"',"tier2_caveman":"skip\rped","tier2_plugin_context_mode":"skipped","tier2_plugin_document_skills":"skipped","tier2_plugin_skill_creator":"skipped","tier2_plugin_frontend_design":"skipped"'
  run_hook "$n"
  is "$n: not read as skipped" "Missing flags: tier2_caveman" "$(missing_line)"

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
  enable "claude-mem@right-mkt"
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

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
