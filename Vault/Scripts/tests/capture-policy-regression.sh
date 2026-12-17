#!/usr/bin/env bash
# Regression test for plan 264: the capture hook's redact() must mask the
# browser companion's session key in URLs of the shape
#   http(s)://host:port/?key=VALUE
# by replacing only VALUE with the existing marker ***REDACTED***. Scheme,
# host, port, "/?key=", any following parameters and the surrounding prose
# must survive. VALUE ends at whitespace, &, #, a quote, ), ], < or >.
# A ?key= URL with no port, or with a path before the query, is not a
# companion URL and must pass through unchanged.
#
# Function leg: extracts redact() from the hook the way redact-regression.sh
# does and feeds it synthetic lines. Hook leg: runs the real hook with
# CLAUDE_PROJECT_DIR and TMPDIR pointed at this test's temporary directory and
# inspects only the capture written there. Session keys are generated at run
# time; no key is stored in this file.
#
# Plan 268 section: checks the Git remote and config rules in
# .claude/settings.json (CAPTURE_SETTINGS overrides the path) against the
# Checkpoint A rule table, with a jq-and-case model of the rule order, and finds
# every agent-run teammate-clone check in tracked files. A model only; the host
# probe in Vault/Plans/268-narrow-git-read-grants.md is the host evidence.
#
# Plan 269 section: runs the real hook in a fixture tree under $T/r269 with aged
# capture files to pin how cleanup really works (whole files, by modification
# time, only when a new session's file is written), then checks that the root
# README's "Be aware" bullet and Vault/README.md's Logs/ row say so.
#
# Plan 272 section: runs the first Stop command from $SETTINGS with bash -c on
# synthetic transcripts under $T, and checks that it counts only the human turns
# capture-log.sh's last_user_text() would take (extracted with sed, never
# copied), stops reading at the sixth, and leaves the second Stop command as is.
#
# Exit 0 = every check passed, 1 = a check failed, 2 = a prerequisite is
# missing (not run, never a pass). Bash 3.2 safe.

set -u

HOOK="${CAPTURE_HOOK:-.claude/hooks/capture-log.sh}"
[ -f "$HOOK" ] || { echo "Cannot find $HOOK. Run this from the repo root."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"
command -v jq >/dev/null 2>&1 || { echo "jq not found (the hook exits silently without it, so the hook leg cannot run)"; exit 2; }
command -v od >/dev/null 2>&1 || { echo "od not found (needed to generate synthetic session keys)"; exit 2; }
[ -r /dev/urandom ] || { echo "/dev/urandom is not readable (needed to generate synthetic session keys)"; exit 2; }
SETTINGS="${CAPTURE_SETTINGS:-.claude/settings.json}"
[ -f "$SETTINGS" ] || { echo "Cannot find $SETTINGS. Run this from the repo root."; exit 2; }
jq -e '.permissions | type == "object"' "$SETTINGS" >/dev/null 2>&1 || { echo "jq cannot read a permissions object in $SETTINGS (plan 268 checks cannot run)"; exit 2; }

# The hook leg is isolated only while the hook takes its capture root from
# CLAUDE_PROJECT_DIR. If that changes, refuse to run it rather than let it
# write into (and prune) the live vault's captures.
if ! grep -qF 'DIR="${CLAUDE_PROJECT_DIR:-.}"' "$HOOK" || ! grep -qF 'CAP_ROOT="$DIR/Vault/Logs/Sessions/Captures"' "$HOOK"; then
  echo "The hook no longer takes its capture root from CLAUDE_PROJECT_DIR; refusing to run it outside an isolated directory."
  exit 2
fi
# Plan 269 seeds aged files and relies on this exact cleanup line to prune them.
if ! grep -qF 'find "$CAP_ROOT"' "$HOOK"; then
  echo "The hook no longer prunes with find \"\$CAP_ROOT\"; plan 269's cleanup checks would not test what it does."
  exit 2
fi
# Plan 272 runs the first Stop command and the hook's last_user_text() predicate.
P272_CMD=$(jq -r '.hooks.Stop[0].hooks[0].command // empty' "$SETTINGS" 2>/dev/null)
case "$P272_CMD" in
  *"Meaningful session"*) ;;
  *) echo "The first Stop command in $SETTINGS is not the 'Meaningful session' reminder (plan 272 checks cannot run)."; exit 2 ;;
esac
P272_PRED=$(sed -n '/^last_user_text() {/,/^}/p' "$HOOK" | sed -e '1,/jq -c /d' -e '/2>\/dev\/null | tail/,$d')
case "$P272_PRED" in
  *'select(.type == "user")'*'select(has("tool_use_id") | not)'*) ;;
  *) echo "Could not extract the jq program of last_user_text() from $HOOK (plan 272 parity checks cannot run)."; exit 2 ;;
esac
jq -c "$P272_PRED" < /dev/null > /dev/null 2>&1 || { echo "The jq program extracted from last_user_text() in $HOOK does not compile."; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/capture-policy-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

# Plan 269 ages files with touch -t. Date arithmetic is -v on BSD and -d on GNU.
# p269_ago DAYS FORMAT prints the UTC date DAYS days ago in FORMAT.
p269_ago() {
  TZ=UTC date -v-"$1"d +"$2" 2>/dev/null || TZ=UTC date -d "$1 days ago" +"$2" 2>/dev/null
}
p269_x=$(p269_ago 92 %Y%m%d%H%M)
case "$p269_x" in
  [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]) ;;
  *) echo "Neither date -v-92d nor date -d '92 days ago' works (plan 269 cannot age its fixture files)."; exit 2 ;;
esac

sed -n '/^redact() {/,/^}/p' "$HOOK" > "$T/fn.sh"
[ -s "$T/fn.sh" ] || { echo "No redact() function found in $HOOK."; exit 2; }

rand_hex() { od -An -tx1 -N"$1" /dev/urandom | tr -d ' \n'; }
# Generated key: 64 hex characters, as crypto.randomBytes(32).toString('hex').
HEX=$(rand_hex 32)
# Persisted key: 32 hex characters, the shortest the server reloads from file.
SHORT=$(rand_hex 16)
# Environment override: URL-safe, with no hexadecimal characters at all.
OVR_RAW=$(rand_hex 18 | tr '0-9a-f' 'G-V')
OVR="${OVR_RAW:0:12}-${OVR_RAW:12:12}_${OVR_RAW:24:12}"
if [ ${#HEX} -ne 64 ] || [ ${#SHORT} -ne 32 ] || [ ${#OVR} -ne 38 ]; then
  echo "Could not generate the synthetic session keys."
  exit 2
fi

M='***REDACTED***'
TAB=$(printf '\t')

LEGS="system"
GNU_RAN=no
if sed --version >/dev/null 2>&1; then
  GNU_RAN=yes
elif command -v gsed >/dev/null 2>&1; then
  mkdir -p "$T/gnubin"
  if ln -s "$(command -v gsed)" "$T/gnubin/sed" 2>/dev/null; then
    LEGS="system gnu"
    GNU_RAN=yes
  fi
fi

leg_path() {
  if [ "$1" = "gnu" ]; then printf '%s' "$T/gnubin:$PATH"; else printf '%s' "$PATH"; fi
}

PASSES=0
FAILS=0
pass() { PASSES=$((PASSES + 1)); echo "PASS  $1"; }
fail() { FAILS=$((FAILS + 1)); echo "FAIL  $1"; }

# True when any 8-character piece of the given key appears in the text.
has_fragment() {
  hf_text=$1
  hf_key=$2
  hf_i=0
  while [ $((hf_i + 8)) -le ${#hf_key} ]; do
    case "$hf_text" in *"${hf_key:$hf_i:8}"*) return 0 ;; esac
    hf_i=$((hf_i + 1))
  done
  return 1
}

# Prints a line with the synthetic keys and tabs shown by name.
show() {
  sh_s=$1
  sh_s=${sh_s//$HEX/<HEX64>}
  sh_s=${sh_s//$SHORT/<HEX32>}
  sh_s=${sh_s//$OVR/<OVERRIDE>}
  sh_s=${sh_s//$TAB/<TAB>}
  printf '%s' "$sh_s"
}

# Replaces @HEX@, @SHORT@ and @OVR@ with this run's synthetic keys.
fill() {
  fl_s=$1
  fl_s=${fl_s//@HEX@/$HEX}
  fl_s=${fl_s//@SHORT@/$SHORT}
  fl_s=${fl_s//@OVR@/$OVR}
  printf '%s\n' "$fl_s"
}

: > "$T/kind"; : > "$T/label"; : > "$T/in"; : > "$T/want"
# add KIND LABEL INPUT WANTED
#   mask     = companion URL; only the key value becomes ***REDACTED***
#   keep     = not a companion URL; must pass through unchanged
#   existing = existing redaction behaviour; must stay as it is today
add() {
  printf '%s\n' "$1" >> "$T/kind"
  printf '%s\n' "$2" >> "$T/label"
  fill "$3" >> "$T/in"
  fill "$4" >> "$T/want"
}

# Hosts, schemes and key kinds.
add mask "localhost, generated 64-hex key, prose after" \
  "Open http://localhost:52341/?key=@HEX@ to see the mock-ups." \
  "Open http://localhost:52341/?key=$M to see the mock-ups."
add mask "IPv4 loopback, persisted 32-hex key" \
  "Companion: http://127.0.0.1:49152/?key=@SHORT@ (local only)" \
  "Companion: http://127.0.0.1:49152/?key=$M (local only)"
add mask "private IPv4 host, non-hex override key" \
  "Try http://192.168.1.20:3000/?key=@OVR@ from the tablet." \
  "Try http://192.168.1.20:3000/?key=$M from the tablet."
add mask "bracketed IPv6 loopback" \
  "IPv6: http://[::1]:52341/?key=@HEX@ works too." \
  "IPv6: http://[::1]:52341/?key=$M works too."
add mask "bracketed IPv6 link-local host" \
  "Use http://[fe80::1]:52341/?key=@SHORT@ on the LAN." \
  "Use http://[fe80::1]:52341/?key=$M on the LAN."
add mask "custom hostname, override key" \
  "Shared at http://studio-mac.local:52341/?key=@OVR@ for the team." \
  "Shared at http://studio-mac.local:52341/?key=$M for the team."
add mask "https scheme" \
  "Proxied at https://companion.example.test:8443/?key=@HEX@ today." \
  "Proxied at https://companion.example.test:8443/?key=$M today."
add mask "Markdown link" \
  "[Open the companion](http://localhost:52341/?key=@HEX@) to continue." \
  "[Open the companion](http://localhost:52341/?key=$M) to continue."
add mask "Markdown link whose text is the URL" \
  "[http://localhost:52341/?key=@SHORT@](http://localhost:52341/?key=@SHORT@) here" \
  "[http://localhost:52341/?key=$M](http://localhost:52341/?key=$M) here"
add mask "two companion URLs on one line" \
  "First http://localhost:52341/?key=@HEX@ then http://127.0.0.1:52342/?key=@OVR@ done." \
  "First http://localhost:52341/?key=$M then http://127.0.0.1:52342/?key=$M done."
add mask "following query parameters survive" \
  "Use http://localhost:52341/?key=@OVR@&theme=dark&v=2 for the dark theme." \
  "Use http://localhost:52341/?key=$M&theme=dark&v=2 for the dark theme."

# Where the key value ends (a space is covered above).
add mask "value ends at end of line" \
  "Open http://localhost:52341/?key=@HEX@" \
  "Open http://localhost:52341/?key=$M"
add mask "value ends at a tab" \
  "url${TAB}http://localhost:52341/?key=@HEX@${TAB}next column" \
  "url${TAB}http://localhost:52341/?key=$M${TAB}next column"
add mask "value ends at #" \
  "See http://localhost:52341/?key=@SHORT@#latest for the newest screen." \
  "See http://localhost:52341/?key=$M#latest for the newest screen."
add mask "value ends at a double quote" \
  "url=\"http://localhost:52341/?key=@HEX@\" was printed" \
  "url=\"http://localhost:52341/?key=$M\" was printed"
add mask "value ends at a single quote" \
  "url='http://localhost:52341/?key=@OVR@' was printed" \
  "url='http://localhost:52341/?key=$M' was printed"
add mask "value ends at )" \
  "(http://localhost:52341/?key=@HEX@) in round brackets" \
  "(http://localhost:52341/?key=$M) in round brackets"
add mask "value ends at ]" \
  "[http://localhost:52341/?key=@SHORT@] in square brackets" \
  "[http://localhost:52341/?key=$M] in square brackets"
add mask "value ends at <" \
  "http://localhost:52341/?key=@HEX@<br> then markup" \
  "http://localhost:52341/?key=$M<br> then markup"
add mask "value ends at >" \
  "<http://localhost:52341/?key=@OVR@> as an autolink" \
  "<http://localhost:52341/?key=$M> as an autolink"

# Not companion URLs: must survive unchanged.
add keep "?key= URL with no port" \
  "http://localhost/?key=@HEX@ has no port" \
  "http://localhost/?key=@HEX@ has no port"
add keep "https ?key= URL with no port" \
  "https://example.com/?key=@SHORT@ has no port either" \
  "https://example.com/?key=@SHORT@ has no port either"
add keep "path before the query" \
  "http://localhost:52341/app?key=@HEX@ has a path" \
  "http://localhost:52341/app?key=@HEX@ has a path"
add keep "path ending in a slash before the query" \
  "http://localhost:52341/app/?key=@OVR@ has a path too" \
  "http://localhost:52341/app/?key=@OVR@ has a path too"
add keep "unrelated URL with a port and no key parameter" \
  "See https://example.com:8080/docs?page=2&sort=asc for details." \
  "See https://example.com:8080/docs?page=2&sort=asc for details."
add keep "ordinary key assignment outside a URL" \
  "Set key=@SHORT@ in the form." \
  "Set key=@SHORT@ in the form."
add keep "plain prose" \
  "Nothing to mask in this sentence." \
  "Nothing to mask in this sentence."
add keep "root URL, port, no key" "See http://localhost:3000/?page=2 now." "See http://localhost:3000/?page=2 now."

# Existing behaviour (covered fully by redact-regression.sh): still unchanged.
add existing "keyword assignment is still redacted as before" \
  "password=\"xxxxxxxxxxxx\" after" \
  "password=$M"

WANT_MASK="wanted: only the key value replaced by $M, keeping scheme, host, port, /?key=, any following parameters and the surrounding prose"
WANT_KEEP="wanted: this is not a companion URL (no port, or a path before the query, or no key parameter), so the line must pass through unchanged"
WANT_EXISTING="wanted: existing redaction behaviour unchanged"

function_leg() {
  fn_leg=$1
  PATH="$(leg_path "$fn_leg")" bash -c ". \"$T/fn.sh\"; redact" < "$T/in" > "$T/got.$fn_leg"
  fn_nin=$(wc -l < "$T/in" | tr -d ' ')
  fn_ngot=$(wc -l < "$T/got.$fn_leg" | tr -d ' ')
  if [ "$fn_nin" != "$fn_ngot" ]; then
    fail "function ($fn_leg sed): redact() returned $fn_ngot lines for $fn_nin in; wanted one line out per line in"
    return
  fi
  while IFS= read -r fn_kind <&3 && IFS= read -r fn_label <&4 && IFS= read -r fn_want <&5 && IFS= read -r fn_got <&6; do
    fn_problem=""
    case "$fn_kind" in
      mask)
        if has_fragment "$fn_got" "$HEX" || has_fragment "$fn_got" "$SHORT" || has_fragment "$fn_got" "$OVR"; then
          fn_problem="part of the session key is still in the line"
        fi
        [ "$fn_got" = "$fn_want" ] || fn_problem="${fn_problem:+$fn_problem; }line differs from the masked form"
        fn_why=$WANT_MASK
        ;;
      keep)
        [ "$fn_got" = "$fn_want" ] || fn_problem="line was changed"
        fn_why=$WANT_KEEP
        ;;
      *)
        [ "$fn_got" = "$fn_want" ] || fn_problem="line differs from today's redaction"
        fn_why=$WANT_EXISTING
        ;;
    esac
    if [ -z "$fn_problem" ]; then
      pass "function ($fn_leg sed) [$fn_kind] $fn_label"
    else
      fail "function ($fn_leg sed) [$fn_kind] $fn_label: $fn_problem; $fn_why"
      echo "        want: $(show "$fn_want")"
      echo "        got:  $(show "$fn_got")"
    fi
  done 3<"$T/kind" 4<"$T/label" 5<"$T/want" 6<"$T/got.$fn_leg"
}

USER_TPL="Please open the companion.
Open http://127.0.0.1:52341/?key=@HEX@ in your browser.
Or use [the link](http://[::1]:52341/?key=@SHORT@&theme=dark) instead.
User prose ends here."
USER_WANT_1="Open http://127.0.0.1:52341/?key=$M in your browser."
USER_WANT_2="Or use [the link](http://[::1]:52341/?key=$M&theme=dark) instead."
ASST_TPL="The companion is ready at <http://localhost:52341/?key=@OVR@>.
Assistant prose ends here."
ASST_WANT_1="The companion is ready at <http://localhost:52341/?key=$M>."

hook_leg() {
  hk_leg=$1
  hk_sid="capture-policy-$hk_leg-$(rand_hex 4)"
  hk_tr="$T/transcript.$hk_leg.jsonl"
  hk_user=$(fill "$USER_TPL")
  hk_asst=$(fill "$ASST_TPL")
  jq -n -c --arg t "$hk_user" '{type:"user",uuid:"u-1",message:{role:"user",content:$t}}' > "$hk_tr" \
    && jq -n -c --arg t "$hk_asst" '{type:"assistant",uuid:"a-1",message:{role:"assistant",content:[{type:"text",text:$t}]}}' >> "$hk_tr" \
    && jq -n -c --arg s "$hk_sid" --arg p "$hk_tr" '{session_id:$s,transcript_path:$p,turn_number:7,hook_event_name:"Stop"}' > "$T/hook-in.$hk_leg.json" \
    || { echo "jq could not build the synthetic hook input."; exit 2; }

  (
    export CLAUDE_PROJECT_DIR="$T"
    export TMPDIR="$T"
    PATH="$(leg_path "$hk_leg")"
    export PATH
    bash "$HOOK" < "$T/hook-in.$hk_leg.json"
  ) >/dev/null 2>&1

  hk_cap=""
  for hk_f in "$T"/Vault/Logs/Sessions/Captures/*/*"$hk_sid".md; do
    [ -f "$hk_f" ] && { hk_cap=$hk_f; break; }
  done
  if [ -z "$hk_cap" ]; then
    fail "hook ($hk_leg sed): the hook wrote no capture under the test directory; wanted one capture file holding the synthetic turn"
    return
  fi
  # The marker first, so an empty or suppressed capture cannot pass.
  if ! grep -qF "<!-- capture: turn=7 " "$hk_cap"; then
    fail "hook ($hk_leg sed): the capture has no turn marker for turn 7; wanted the synthetic turn captured (masking not checked)"
    return
  fi
  pass "hook ($hk_leg sed): capture holds the turn marker for turn 7"

  hk_missing=""
  for hk_line in "**User:**" "**Assistant:**" "Please open the companion." "User prose ends here." "Assistant prose ends here."; do
    grep -qxF -- "$hk_line" "$hk_cap" || hk_missing="${hk_missing:+$hk_missing | }$hk_line"
  done
  if [ -z "$hk_missing" ]; then
    pass "hook ($hk_leg sed): capture keeps both turns and their prose"
  else
    fail "hook ($hk_leg sed): capture is missing: $hk_missing; wanted both turns and their prose kept"
  fi

  hk_user_out=$(sed -n '/^\*\*User:\*\*$/,/^\*\*Assistant:\*\*$/p' "$hk_cap")
  hk_asst_out=$(sed -n '/^\*\*Assistant:\*\*$/,$p' "$hk_cap")
  if has_fragment "$hk_user_out" "$HEX" || has_fragment "$hk_user_out" "$SHORT"; then
    fail "hook ($hk_leg sed): user turn: part of a session key reached the capture; wanted every companion URL key value replaced by $M"
  else
    pass "hook ($hk_leg sed): user turn: no part of a session key in the capture"
  fi
  if has_fragment "$hk_asst_out" "$OVR"; then
    fail "hook ($hk_leg sed): assistant turn: part of a session key reached the capture; wanted every companion URL key value replaced by $M"
  else
    pass "hook ($hk_leg sed): assistant turn: no part of a session key in the capture"
  fi

  hk_missing=""
  for hk_line in "$USER_WANT_1" "$USER_WANT_2" "$ASST_WANT_1"; do
    grep -qxF -- "$hk_line" "$hk_cap" || hk_missing="${hk_missing:+$hk_missing | }$hk_line"
  done
  if [ -z "$hk_missing" ]; then
    pass "hook ($hk_leg sed): masked URLs appear in the capture with structure and prose kept"
  else
    fail "hook ($hk_leg sed): capture lacks the masked line(s): $hk_missing; $WANT_MASK"
  fi
}

for leg in $LEGS; do
  function_leg "$leg"
  hook_leg "$leg"
done

if [ "$GNU_RAN" = no ]; then
  echo "NOTE: GNU sed was not run (no gsed found); this is not counted as a pass."
fi

# ===========================================================================
# Plan 268: narrow pre-approved Git configuration and remote reads.
#
# This section is a MODEL of the permission rule table. It reads the Bash(...)
# patterns from the settings file with jq and matches command strings with
# bash `case` patterns (* is the only wildcard), in the order deny, ask,
# allow, else "classifier" (no rule matches; the auto-mode classifier judges
# it). It does NOT show what Claude Code does: the host's handling of compound
# commands, quoting, redirects and rule order is not modelled. The evidence for
# host behaviour is the host probe recorded in
# Vault/Plans/268-narrow-git-read-grants.md.
#
# Checks: (1) settings shape, (2) the rule-table model on command strings,
# (3) discovery of every agent-run teammate-clone check in tracked files, and
# self-checks on copies under $T/p268: a copy with the plan's table applied
# must pass, and four broken copies must be reported.
# ===========================================================================

echo "NOTE: plan 268 checks are a model of the rule table in $SETTINGS, not evidence of what Claude Code does; the host probe in Vault/Plans/268-narrow-git-read-grants.md is that evidence."

P268="$T/p268"
mkdir -p "$P268"
P268_CHECK='git remote get-url --push origin'
# Discovery anchor: also catches script forms such as `git -C "$DIR" remote ...`.
P268_ANCHOR='remote get-url --push origin'
P268_BARE='[ "$(git remote get-url --push origin 2>/dev/null)" = "no_push" ]'
P268_IF='if [ "$(git remote get-url --push origin 2>/dev/null)" = "no_push" ]; then q=$d/IMPORT.local.md; else q=$d/IMPORT.md; fi'

cat > "$P268/want-allow" <<'EOF'
Bash(git remote)
Bash(git remote get-url --push origin)
Bash(git remote set-url --push origin no_push)
Bash(git config --get core.hooksPath)
EOF
cat > "$P268/broad-allow" <<'EOF'
Bash(git remote -v)
Bash(git remote get-url *)
Bash(git config --get *)
Bash(git config --list)
EOF
cat > "$P268/want-ask-edit" <<'EOF'
Edit(Vault/Scripts/**)
Edit(.githooks/**)
Edit(Vault/Rules/**)
EOF
cat > "$P268/want-ask" <<'EOF'
Bash(git remote -v*)
Bash(git remote --verbose*)
Bash(git remote show*)
Bash(git remote get-url origin*)
Bash(git remote get-url --all*)
Bash(git remote get-url --push --all*)
Bash(git -C * remote *)
Bash(git config --list*)
Bash(git config -l*)
Bash(git config list*)
Bash(git config --get-regexp*)
Bash(git config --get-all*)
Bash(git config --get-urlmatch*)
Bash(git config *remote.*)
Bash(git config *url.*)
Bash(git config *http.*)
Bash(git config *credential*)
Bash(git -C * config *)
EOF
cat > "$P268/want-deny" <<'EOF'
Bash(git log *--output*)
Bash(git diff *--output*)
Bash(git show *--output*)
Bash(git diff *--no-index*)
Bash(git blame *--con*)
EOF
# Allow entries outside Git remote and config that must stay. Not the full
# list: the count below pins the rest.
cat > "$P268/keep-allow" <<'EOF'
Bash(git fetch origin main)
Bash(git status *)
Bash(git log *)
Bash(git ls-files *)
Bash(printenv CLAUDE_CODE_ENTRYPOINT)
Read
WebFetch(domain:code.claude.com)
Edit(Vault/**)
Edit(Workspace/Chats/**)
EOF
# Update P268_OTHER_ALLOW when an allow entry outside Git remote and config is
# deliberately added or removed; update P268_DENY_COUNT likewise for deny.
P268_OTHER_ALLOW=48
P268_DENY_COUNT=31

# Expected answers from the model, one "want<TAB>command" per line.
cat > "$P268/want-model" <<'EOF'
allow	git remote get-url --push origin
allow	git remote
allow	git remote set-url --push origin no_push
allow	git config --get core.hooksPath
ask	git remote -v
ask	git remote --verbose
ask	git remote show origin
ask	git remote get-url origin
ask	git remote get-url --all origin
ask	git remote get-url --push --all origin
ask	git -C Resources/Git/some-repo remote get-url origin
ask	git config --list
ask	git config -l
ask	git config list
ask	git config --get-regexp url
ask	git config --get-all remote.origin.url
ask	git config --get-urlmatch http https://example.invalid
ask	git config --get remote.origin.url
ask	git config --get url.https://example.invalid/.insteadOf
ask	git config --get http.extraHeader
ask	git config --get credential.helper
ask	git -C . config --list
classifier	git config --get user.name
classifier	git remote get-url upstream
classifier	git config --get HTTP.extraHeader
EOF
# Strings that no ask or deny pattern may match.
printf '%s\n' "$P268_CHECK" "$P268_CHECK 2>/dev/null" "$P268_BARE" "$P268_IF" > "$P268/never-ask"

p268_ok() { printf 'ok\t%s\n' "$1"; }
p268_bad() { printf 'bad\t%s\n' "$1"; }

# p268_load SETTINGS DIR: writes DIR/allow, DIR/ask, DIR/deny (every entry, one
# per line), DIR/defaultMode, and DIR/<kind>.glob (the Bash(...) bodies with
# backslash, ? and [ escaped, so * is the only wildcard in `case`).
p268_load() {
  pl_s=$1
  pl_d=$2
  mkdir -p "$pl_d" || return 1
  for pl_k in allow ask deny; do
    jq -r --arg k "$pl_k" '(.permissions[$k] // [])[]' "$pl_s" > "$pl_d/$pl_k" || return 1
    : > "$pl_d/$pl_k.glob"
    while IFS= read -r pl_e; do
      case "$pl_e" in 'Bash('*')') ;; *) continue ;; esac
      pl_g=${pl_e#'Bash('}
      pl_g=${pl_g%')'}
      pl_g=${pl_g//\\/\\\\}
      pl_g=${pl_g//\?/\\?}
      pl_g=${pl_g//\[/\\[}
      printf '%s\n' "$pl_g" >> "$pl_d/$pl_k.glob"
    done < "$pl_d/$pl_k"
  done
  jq -r '.permissions.defaultMode // ""' "$pl_s" > "$pl_d/defaultMode" || return 1
}

# p268_decide RULESDIR COMMAND: deny, ask, allow or classifier.
p268_decide() {
  for pd_k in deny ask allow; do
    while IFS= read -r pd_g; do
      case "$2" in $pd_g) echo "$pd_k"; return 0 ;; esac
    done < "$1/$pd_k.glob"
  done
  echo classifier
}

# p268_hits RULESDIR KIND COMMAND: every KIND pattern that matches COMMAND.
p268_hits() {
  while IFS= read -r ph_g; do
    case "$3" in $ph_g) printf '%s\n' "$ph_g" ;; esac
  done < "$1/$2.glob"
}

# p268_shape RULESDIR: settings-shape assertions as ok/bad lines.
p268_shape() {
  ps_d=$1
  while IFS= read -r ps_e; do
    if grep -qxF -- "$ps_e" "$ps_d/allow"; then p268_ok "settings: allow holds $ps_e"
    else p268_bad "settings: allow holds $ps_e: missing; wanted this exact grant"; fi
  done < "$P268/want-allow"
  while IFS= read -r ps_e; do
    if grep -qxF -- "$ps_e" "$ps_d/allow"; then p268_bad "settings: allow drops broad $ps_e: still present; wanted it removed"
    else p268_ok "settings: allow drops broad $ps_e"; fi
  done < "$P268/broad-allow"
  ps_x=$(grep -E '^Bash\(git (remote|config)' "$ps_d/allow" | grep -vxF -f "$P268/want-allow" | tr '\n' '|')
  if [ -z "$ps_x" ]; then p268_ok "settings: no other allow entry starts Bash(git remote or Bash(git config"
  else p268_bad "settings: no other allow entry starts Bash(git remote or Bash(git config: found ${ps_x%|}"; fi
  if [ "$(sed -n '1,3p' "$ps_d/ask")" = "$(cat "$P268/want-ask-edit")" ]; then p268_ok "settings: ask starts with the three Edit entries in order"
  else p268_bad "settings: ask starts with the three Edit entries in order: first three are $(sed -n '1,3p' "$ps_d/ask" | tr '\n' '|')"; fi
  while IFS= read -r ps_e; do
    if grep -qxF -- "$ps_e" "$ps_d/ask"; then p268_ok "settings: ask holds $ps_e"
    else p268_bad "settings: ask holds $ps_e: missing; wanted this prompt rule"; fi
  done < "$P268/want-ask"
  ps_x=$(grep -vxF -f "$P268/want-ask-edit" -f "$P268/want-ask" "$ps_d/ask" | tr '\n' '|')
  if [ -z "$ps_x" ]; then p268_ok "settings: ask holds nothing beyond the three Edit entries and the 18 Git entries"
  else p268_bad "settings: ask holds nothing beyond the three Edit entries and the 18 Git entries: found ${ps_x%|}"; fi
  ps_m=$(cat "$ps_d/defaultMode")
  if [ "$ps_m" = auto ]; then p268_ok "settings: defaultMode is auto"
  else p268_bad "settings: defaultMode is auto: found '$ps_m'"; fi
  while IFS= read -r ps_e; do
    if grep -qxF -- "$ps_e" "$ps_d/deny"; then p268_ok "settings: deny holds $ps_e"
    else p268_bad "settings: deny holds $ps_e: missing"; fi
  done < "$P268/want-deny"
  ps_n=$(grep -c '' "$ps_d/deny")
  if [ "$ps_n" -eq "$P268_DENY_COUNT" ]; then p268_ok "settings: deny has $P268_DENY_COUNT entries"
  else p268_bad "settings: deny has $P268_DENY_COUNT entries: found $ps_n; wanted the deny list unchanged"; fi
  ps_n=$(grep -vcE '^Bash\(git (remote|config)' "$ps_d/allow")
  if [ "$ps_n" -eq "$P268_OTHER_ALLOW" ]; then p268_ok "settings: $P268_OTHER_ALLOW allow entries outside Git remote and config"
  else p268_bad "settings: $P268_OTHER_ALLOW allow entries outside Git remote and config: found $ps_n; wanted them unchanged (update the count only for a deliberate change)"; fi
  while IFS= read -r ps_e; do
    if grep -qxF -- "$ps_e" "$ps_d/allow"; then p268_ok "settings: allow keeps $ps_e"
    else p268_bad "settings: allow keeps $ps_e: missing"; fi
  done < "$P268/keep-allow"
}

# p268_model RULESDIR: rule-table model assertions as ok/bad lines.
p268_model() {
  while IFS="$TAB" read -r pm_w pm_c; do
    pm_d=$(p268_decide "$1" "$pm_c")
    if [ "$pm_d" = "$pm_w" ]; then p268_ok "model: '$pm_c' -> $pm_w"
    else
      case "$pm_w" in
        allow) pm_y="wanted the approved exact read to run without a prompt" ;;
        ask) pm_y="wanted a prompt from an ask rule" ;;
        *) pm_y="documented residual: wanted no rule to match, leaving it to the classifier" ;;
      esac
      p268_bad "model: '$pm_c' -> $pm_w: got $pm_d; $pm_y"
    fi
  done < "$P268/want-model"
  while IFS= read -r pm_c; do
    pm_h=$( { p268_hits "$1" ask "$pm_c"; p268_hits "$1" deny "$pm_c"; } | tr '\n' '|')
    if [ -z "$pm_h" ]; then p268_ok "model: no ask or deny pattern matches '$pm_c'"
    else p268_bad "model: no ask or deny pattern matches '$pm_c': matched ${pm_h%|}"; fi
  done < "$P268/never-ask"
}

# p268_discover ROOT LISTFILE RULESDIR: finds the teammate check in the files
# named in LISTFILE (paths relative to ROOT). Lines: ok/bad, or "script" for
# occurrences in .sh and .bat files, which scripts run, not the agent.
p268_discover() {
  pv_rules=$3
  pv_files=0
  pv_seen="|"
  if [ -s "$2" ]; then
    (cd "$1" && tr '\n' '\0' < "$2" | xargs -0 grep -nHIF -e "$P268_ANCHOR" -e '= "no_push" ]' -- 2>/dev/null) > "$pv_rules.hits"
  else
    : > "$pv_rules.hits"
  fi
  while IFS= read -r pv_l; do
    pv_f=${pv_l%%:*}
    pv_r=${pv_l#*:}
    pv_n=${pv_r%%:*}
    pv_t=${pv_r#*:}
    case "$pv_t" in
      *"$P268_ANCHOR"*)
        case "$pv_seen" in *"|$pv_f|"*) ;; *) pv_seen="$pv_seen$pv_f|"; pv_files=$((pv_files + 1)) ;; esac
        ;;
    esac
    case "$pv_f" in *.sh|*.bat) printf 'script\t%s:%s\n' "$pv_f" "$pv_n"; continue ;; esac
    # The settings file: only the exact allow entry, as a JSON string with an
    # optional trailing comma, is a known kind ("permission rule").
    case "$pv_f" in
      .claude/settings.json|*/.claude/settings.json)
        pv_s=${pv_t%$'\r'}
        pv_s=${pv_s#"${pv_s%%[! $TAB]*}"}
        pv_s=${pv_s%"${pv_s##*[! $TAB]}"}
        pv_s=${pv_s%,}
        if [ "$pv_s" = "\"Bash($P268_CHECK)\"" ]; then
          printf 'rule\t%s:%s\n' "$pv_f" "$pv_n"
        else
          p268_bad "discovery: $pv_f:$pv_n (permission rule): mentions the teammate lookup in something other than the exact allow entry \"Bash($P268_CHECK)\""
        fi
        continue
        ;;
    esac
    case "$pv_t" in
      *'[ "$('*')" = "no_push" ]'*) ;;
      *) p268_bad "discovery: $pv_f:$pv_n (unknown form): mentions the teammate check outside the bare [ ... ] or if [ ... ]; then form, and is not a script (.sh, .bat)"; continue ;;
    esac
    pv_rest=$pv_t
    while :; do
      case "$pv_rest" in *'[ "$('*')" = "no_push" ]'*) ;; *) break ;; esac
      pv_pre=${pv_rest%%'[ "$('*}
      case "$pv_pre" in *'if ') pv_form='if ... then' ;; *) pv_form=bare ;; esac
      pv_x=${pv_rest#*'[ "$('}
      pv_c=${pv_x%%')" = "no_push" ]'*}
      pv_rest=${pv_x#*')" = "no_push" ]'}
      pv_c=${pv_c%' 2>/dev/null'}
      pv_d=$(p268_decide "$pv_rules" "$pv_c")
      if [ "$pv_c" = "$P268_CHECK" ] && [ "$pv_d" = allow ]; then
        p268_ok "discovery: $pv_f:$pv_n ($pv_form) runs '$P268_CHECK', which the model allows"
      else
        p268_bad "discovery: $pv_f:$pv_n ($pv_form) runs '$pv_c' (model: $pv_d); wanted exactly '$P268_CHECK', answered allow"
      fi
    done
  done < "$pv_rules.hits"
  if [ "$pv_files" -gt 0 ]; then p268_ok "discovery: $pv_files file(s) hold '$P268_ANCHOR'"
  else p268_bad "discovery: found no file holding '$P268_ANCHOR'; wanted at least one (zero is a failure, not a skip)"; fi
}

# p268_report FILE: turns ok/bad/script lines into pass/fail/NOTE output.
p268_report() {
  while IFS="$TAB" read -r pr_k pr_m; do
    case "$pr_k" in
      ok) pass "plan 268 $pr_m" ;;
      bad) fail "plan 268 $pr_m" ;;
      script) echo "NOTE  plan 268 discovery: $pr_m is script-run, not subject to permission rules" ;;
      rule) echo "NOTE  plan 268 discovery: $pr_m is the exact permission rule for the lookup, not a check the agent runs" ;;
    esac
  done < "$1"
}

# p268_expect_bad FILE LABEL SELF: passes SELF when FILE reports LABEL as bad.
p268_expect_bad() {
  if grep -qF -- "bad$TAB$2" "$1"; then pass "plan 268 self-check: $3"
  else fail "plan 268 self-check: $3: not reported; wanted a failure starting '$2'"; fi
}

# (1) and (2) against the real settings file.
p268_load "$SETTINGS" "$P268/real" || { echo "jq could not read the permissions in $SETTINGS."; exit 2; }
p268_shape "$P268/real" > "$P268/real.shape"
p268_report "$P268/real.shape"
p268_model "$P268/real" > "$P268/real.model"
p268_report "$P268/real.model"

# (3) Discovery over tracked files, tests and the changelog left out.
git ls-files -z 2>/dev/null | tr '\0' '\n' | grep -v -e '^Vault/Scripts/tests/' -e '^CHANGELOG\.md$' -e '^Vault/Logs/CHANGELOG-Archive\.md$' > "$P268/tracked"
p268_discover . "$P268/tracked" "$P268/real" > "$P268/real.discover"
p268_report "$P268/real.discover"

# Self-check: a copy with the plan 268 table applied must pass (1) and (2).
jq -R . "$P268/want-allow" | jq -s . > "$P268/want-allow.json" \
  && jq -R . "$P268/broad-allow" | jq -s . > "$P268/broad-allow.json" \
  && jq -R . "$P268/want-ask" | jq -s . > "$P268/want-ask.json" \
  && jq --slurpfile keep "$P268/want-allow.json" --slurpfile broad "$P268/broad-allow.json" --slurpfile ask "$P268/want-ask.json" '
      ($keep[0] + $broad[0]) as $drop
      | .permissions.allow = $keep[0] + (.permissions.allow | map(. as $e | select(($drop | map(. == $e) | any) | not)))
      | .permissions.ask = ((.permissions.ask | map(. as $e | select(($ask[0] | map(. == $e) | any) | not))) + $ask[0])
    ' "$SETTINGS" > "$P268/target.json" \
  && jq '.permissions.ask += ["Bash(git remote get-url *)"]' "$P268/target.json" > "$P268/neg-a.json" \
  && jq '.permissions.allow += ["Bash(git config --get *)"]' "$P268/target.json" > "$P268/neg-b.json" \
  && jq '.permissions.ask -= ["Bash(git config *credential*)"]' "$P268/target.json" > "$P268/neg-c.json" \
  || { echo "jq could not build the plan 268 settings copies."; exit 2; }
for p268_c in target neg-a neg-b neg-c; do
  p268_load "$P268/$p268_c.json" "$P268/$p268_c" || { echo "jq could not read the $p268_c copy."; exit 2; }
  { p268_shape "$P268/$p268_c"; p268_model "$P268/$p268_c"; } > "$P268/$p268_c.out"
done
p268_x=$(grep "^bad$TAB" "$P268/target.out" | cut -f2 | head -3 | tr '\n' '|')
if [ -z "$p268_x" ]; then pass "plan 268 self-check: a copy with the plan 268 table applied passes every settings and model check"
else fail "plan 268 self-check: a copy with the plan 268 table applied passes every settings and model check: ${p268_x%|}"; fi

# (4a) A wildcard get-url ask rule would catch the teammate lookup.
p268_x=$(p268_decide "$P268/neg-a" "$P268_CHECK")
if [ "$p268_x" = ask ]; then pass "plan 268 self-check (a): with Bash(git remote get-url *) in ask, the model answers ask for '$P268_CHECK'"
else fail "plan 268 self-check (a): with Bash(git remote get-url *) in ask, the model answers ask for '$P268_CHECK': got $p268_x"; fi
p268_expect_bad "$P268/neg-a.out" "model: '$P268_CHECK' -> allow" "(a) the model check reports the wildcard get-url ask rule"
# (4b) The broad config read put back in allow.
p268_expect_bad "$P268/neg-b.out" "settings: allow drops broad Bash(git config --get *)" "(b) the settings check reports Bash(git config --get *) back in allow"
# (4c) One of the 18 ask entries removed.
p268_expect_bad "$P268/neg-c.out" "settings: ask holds Bash(git config *credential*)" "(c) the settings check reports a missing ask entry"
p268_expect_bad "$P268/neg-c.out" "model: 'git config --get credential.helper' -> ask" "(c) the model check reports the credential read no longer prompting"

# (4d) A document copy whose check reads `git remote get-url origin`, beside a
# correct check and a mention outside any known form.
mkdir -p "$P268/doc/.claude/commands"
{
  printf '%s\n' '[ "$(git remote get-url origin 2>/dev/null)" = "no_push" ]'
  printf '%s\n' "$P268_BARE"
  printf '%s\n' "Run $P268_CHECK by hand."
} > "$P268/doc/.claude/commands/teammate.md"
printf '%s\n' '.claude/commands/teammate.md' > "$P268/doc.list"
p268_discover "$P268/doc" "$P268/doc.list" "$P268/target" > "$P268/doc.out"
p268_expect_bad "$P268/doc.out" "discovery: .claude/commands/teammate.md:1 (bare) runs 'git remote get-url origin'" "(d) discovery reports a check that reads 'git remote get-url origin'"
p268_expect_bad "$P268/doc.out" "discovery: .claude/commands/teammate.md:3 (unknown form)" "(d) discovery reports a mention outside a known form"
if grep -qF -- "ok${TAB}discovery: .claude/commands/teammate.md:2 (bare)" "$P268/doc.out"; then pass "plan 268 self-check: (d) discovery accepts the correct check in the same copy"
else fail "plan 268 self-check: (d) discovery accepts the correct check in the same copy: not accepted"; fi
# Settings-file occurrences: the exact allow entry is accepted; a different
# rule string mentioning the lookup (here with a trailing wildcard) is not.
{
  printf '      "Bash(%s)",\n' "$P268_CHECK"
  printf '      "Bash(%s *)",\n' "$P268_CHECK"
} > "$P268/doc/.claude/settings.json"
printf '%s\n' '.claude/settings.json' > "$P268/rule.list"
p268_discover "$P268/doc" "$P268/rule.list" "$P268/target" > "$P268/rule.out"
if grep -qxF -- "rule${TAB}.claude/settings.json:1" "$P268/rule.out" && ! grep -qF -- "bad${TAB}discovery: .claude/settings.json:1 " "$P268/rule.out"; then
  pass "plan 268 self-check: discovery accepts the exact allow entry in a settings copy as a permission rule"
else
  fail "plan 268 self-check: discovery accepts the exact allow entry in a settings copy as a permission rule: not accepted"
fi
p268_expect_bad "$P268/rule.out" "discovery: .claude/settings.json:2 (permission rule)" "discovery reports a different rule string that mentions the lookup"
p268_discover "$P268/doc" "$P268/doc.list" "$P268/neg-a" > "$P268/doc-a.out"
p268_expect_bad "$P268/doc-a.out" "discovery: .claude/commands/teammate.md:2 (bare) runs '$P268_CHECK' (model: ask)" "(a) discovery reports the correct check once a wildcard get-url ask rule exists"

# ===========================================================================
# Plan 269: document what capture cleanup really does.
#
# Behaviour: the real hook runs against a fixture tree under $T/r269 (never $T
# itself, where plan 264's legs prune), with CLAUDE_PROJECT_DIR, TMPDIR and the
# working directory all inside it. Seeds are aged 89 and 92 days, clear of the
# 90-91 day boundary where BSD find rounds up and GNU find truncates.
#
# Documents: the root README bullet and the Vault/README.md Logs/ row, found by
# the anchor text their line starts with, never by line number. Self-checks run
# on synthetic copies under $T/r269 only.
# ===========================================================================

R269="$T/r269"
P269_CAPS="$R269/proj/Vault/Logs/Sessions/Captures"
mkdir -p "$R269/tmp" "$P269_CAPS" || { echo "Could not create the plan 269 fixture tree."; exit 2; }

# p269_seed DAYS SESSION: writes a one-turn-old capture file aged DAYS days.
p269_seed() {
  ps_dir="$P269_CAPS/$(p269_ago "$1" %Y)"
  ps_f="$ps_dir/$(p269_ago "$1" %Y-%m-%d)-$2.md"
  mkdir -p "$ps_dir" && printf '# Session %s — captured turns\n\n' "$2" > "$ps_f" \
    && TZ=UTC touch -t "$(p269_ago "$1" %Y%m%d%H%M)" "$ps_f" \
    || { echo "Could not seed the plan 269 capture file for $2."; exit 2; }
  printf '%s' "$ps_f"
}

# p269_run SESSION: runs the hook for one synthetic Stop turn of SESSION,
# isolated to the fixture tree.
p269_run() {
  pr_tr="$R269/transcript-$1.jsonl"
  jq -n -c '{type:"user",uuid:"u-1",message:{role:"user",content:"Synthetic plan 269 prompt."}}' > "$pr_tr" \
    && jq -n -c '{type:"assistant",uuid:"a-1",message:{role:"assistant",content:[{type:"text",text:"Synthetic plan 269 reply."}]}}' >> "$pr_tr" \
    && jq -n -c --arg s "$1" --arg p "$pr_tr" '{session_id:$s,transcript_path:$p,turn_number:3,hook_event_name:"Stop"}' > "$R269/in-$1.json" \
    || { echo "jq could not build the plan 269 hook input."; exit 2; }
  (
    cd "$R269/proj" || exit 1
    export CLAUDE_PROJECT_DIR="$R269/proj"
    export TMPDIR="$R269/tmp"
    bash "$HOOK" < "$R269/in-$1.json"
  ) >/dev/null 2>&1
}

P269_OLD=$(p269_seed 92 "r269-unrelated-old")
P269_KEEP=$(p269_seed 89 "r269-unrelated-recent")
P269_RES=$(p269_seed 92 "r269-resumed")
# p269_seed runs in a subshell, so its exit 2 only ends that; check the files here.
for p269_f in "$P269_OLD" "$P269_KEEP" "$P269_RES"; do
  [ -f "$p269_f" ] || { echo "Could not seed the plan 269 capture files."; exit 2; }
done
P269_DAY="$R269/one-day-ago"
: > "$P269_DAY" && TZ=UTC touch -t "$(p269_ago 1 %Y%m%d%H%M)" "$P269_DAY" || { echo "Could not create the plan 269 reference file."; exit 2; }

# The seeds must really sit either side of the cut-off, or the checks below prove nothing.
p269_x=$(find "$P269_CAPS" -type f -name '*.md' -mtime +90 | wc -l | tr -d ' ')
if [ "$p269_x" = 2 ] && [ -n "$(find "$P269_OLD" -mtime +90)" ] && [ -n "$(find "$P269_RES" -mtime +90)" ]; then
  pass "plan 269 fixture: the two 92-day seeds are eligible under find -mtime +90 and the 89-day seed is not"
else
  fail "plan 269 fixture: wanted exactly the two 92-day seeds eligible under find -mtime +90; found $p269_x eligible"
fi

# Resume an existing session: the hook appends to its file and runs no cleanup.
p269_run "r269-resumed"
if [ -f "$P269_RES" ] && grep -qF "<!-- capture: turn=3 " "$P269_RES"; then
  pass "plan 269 resume: the turn is appended to the resumed session's existing file"
else
  fail "plan 269 resume: the resumed session's file is missing or lacks the new turn; wanted the turn appended to the existing file"
fi
if [ -f "$P269_RES" ] && [ -n "$(find "$P269_RES" -newer "$P269_DAY")" ] && [ -z "$(find "$P269_RES" -mtime +90)" ]; then
  pass "plan 269 resume: the resumed file's modification time is refreshed (no longer older than 90 days)"
else
  fail "plan 269 resume: the resumed file's modification time was not refreshed; wanted it modified within the last day"
fi
p269_x=$(find "$P269_CAPS" -type f -name '*.md' | wc -l | tr -d ' ')
if [ "$p269_x" = 3 ]; then pass "plan 269 resume: no new capture file is written"
else fail "plan 269 resume: wanted the 3 seeded files and no new one; found $p269_x"; fi
if [ -f "$P269_OLD" ]; then
  pass "plan 269 resume: the unrelated 92-day file survives (resuming runs no cleanup)"
else
  fail "plan 269 resume: the unrelated 92-day file was deleted; wanted it kept, because a resumed session writes no new file and so runs no cleanup"
fi

# A brand-new session: its first saved turn writes a new file and runs cleanup.
p269_run "r269-new"
p269_new=""
for p269_f in "$P269_CAPS"/*/*r269-new.md; do
  [ -f "$p269_f" ] && { p269_new=$p269_f; break; }
done
if [ -n "$p269_new" ]; then
  pass "plan 269 new session: the hook writes a new capture file"
  if [ ! -e "$P269_OLD" ]; then pass "plan 269 new session: the unrelated 92-day file is deleted"
  else fail "plan 269 new session: the unrelated 92-day file survived; wanted it deleted when a new session's file is written"; fi
  if [ -f "$P269_KEEP" ]; then pass "plan 269 new session: the 89-day file survives"
  else fail "plan 269 new session: the 89-day file was deleted; wanted only files older than 90 days removed"; fi
  if [ -f "$P269_RES" ]; then pass "plan 269 new session: the refreshed resumed file survives"
  else fail "plan 269 new session: the refreshed resumed file was deleted; wanted it kept"; fi
else
  fail "plan 269 new session: the hook wrote no capture file for the new session; wanted one (cleanup not checked)"
fi

# p269_doc NAME FILE ANCHOR KIND: prints ok/bad lines for one document part.
# KIND root also requires the separate transcript notice and no-off-switch text.
P269_NEED="best-effort|modified more than 90 days ago|resumed session"
P269_BAN="kept 90 days|90-day limit|when a new session starts"
P269_KEEP_ROOT="cleanupPeriodDays|365|no off switch"
p269_doc() {
  pd_n=$(awk -v a="$3" 'index($0, a) == 1' "$2" 2>/dev/null | wc -l | tr -d ' ')
  if [ "$pd_n" != 1 ]; then
    printf 'bad\tdocs: %s: found %s lines starting %s; wanted exactly one\n' "$1" "$pd_n" "$3"
    return
  fi
  printf 'ok\tdocs: %s: found once by its anchor\n' "$1"
  pd_text=$(awk -v a="$3" 'index($0, a) == 1' "$2")
  pd_old_ifs=$IFS
  IFS='|'
  for pd_p in $P269_NEED; do
    if printf '%s\n' "$pd_text" | grep -qiF -- "$pd_p"; then printf 'ok\tdocs: %s says %s\n' "$1" "'$pd_p'"
    else printf 'bad\tdocs: %s lacks %s\n' "$1" "'$pd_p'"; fi
  done
  for pd_p in $P269_BAN; do
    if printf '%s\n' "$pd_text" | grep -qiF -- "$pd_p"; then printf 'bad\tdocs: %s still promises %s\n' "$1" "'$pd_p'"
    else printf 'ok\tdocs: %s does not promise %s\n' "$1" "'$pd_p'"; fi
  done
  if [ "$4" = root ]; then
    for pd_p in $P269_KEEP_ROOT; do
      if printf '%s\n' "$pd_text" | grep -qF -- "$pd_p"; then printf 'ok\tdocs: %s keeps %s\n' "$1" "'$pd_p'"
      else printf 'bad\tdocs: %s lost %s\n' "$1" "'$pd_p'"; fi
    done
  fi
  IFS=$pd_old_ifs
}

p269_report() {
  while IFS="$TAB" read -r pr_k pr_m; do
    case "$pr_k" in
      ok) pass "plan 269 $pr_m" ;;
      bad) fail "plan 269 $pr_m" ;;
    esac
  done < "$1"
}

# p269_expect_bad FILE LABEL SELF: passes SELF when FILE reports LABEL as bad.
p269_expect_bad() {
  if grep -qF -- "bad$TAB$2" "$1"; then pass "plan 269 self-check: $3"
  else fail "plan 269 self-check: $3: not reported; wanted a failure starting '$2'"; fi
}

P269_ROOT_ANCHOR='- Be aware: a Stop hook saves every turn'
P269_ROW_ANCHOR='| `Logs/`'
p269_doc "README.md Be aware bullet" README.md "$P269_ROOT_ANCHOR" root > "$R269/real-root.out"
p269_report "$R269/real-root.out"
p269_doc "Vault/README.md Logs/ row" Vault/README.md "$P269_ROW_ANCHOR" row > "$R269/real-row.out"
p269_report "$R269/real-row.out"

# Self-checks. Synthetic good text, written here, never Sam's wording.
P269_B1="$P269_ROOT_ANCHOR as plain text. Cleanup is best-effort: when a new session's first turn is saved, the hook deletes whole capture files modified more than 90 days ago."
P269_B2=" Each turn in a resumed session refreshes its file, so old turns can stay longer."
P269_B3=" The hook has no off switch. This vault sets \`cleanupPeriodDays\` to 365."
P269_W1="$P269_ROW_ANCHOR        | Logs. \`Sessions/Captures/\` holds captures (git-ignored; best-effort cleanup removes files modified more than 90 days ago"
P269_W2=", and a resumed session keeps its file fresh"
P269_W3="). |"
# p269_copy FILE LINE...: writes a small document with filler around the lines.
p269_copy() {
  pc_f=$1; shift
  { printf '# Synthetic copy\n\n- Another bullet.\n'; printf '%s\n' "$@"; printf -- '- A closing bullet.\n'; } > "$pc_f"
}
# p269_inject SRC ANCHOR SUFFIX DEST: appends SUFFIX to the anchor line.
p269_inject() {
  awk -v a="$2" -v s="$3" 'index($0, a) == 1 { $0 = $0 s } { print }' "$1" > "$4"
}
p269_copy "$R269/good-root.md" "$P269_B1$P269_B2$P269_B3"
p269_copy "$R269/good-row.md" "$P269_W1$P269_W2$P269_W3"
p269_copy "$R269/nores-root.md" "$P269_B1$P269_B3"
p269_copy "$R269/nores-row.md" "$P269_W1$P269_W3"
p269_copy "$R269/dup-root.md" "$P269_B1$P269_B2$P269_B3" "$P269_B1$P269_B2$P269_B3"
p269_copy "$R269/none-row.md" "| \`Other/\` | $P269_W2 |"

p269_doc "good bullet copy" "$R269/good-root.md" "$P269_ROOT_ANCHOR" root > "$R269/good-root.out"
p269_doc "good row copy" "$R269/good-row.md" "$P269_ROW_ANCHOR" row > "$R269/good-row.out"
for p269_c in root row; do
  p269_x=$(grep "^bad$TAB" "$R269/good-$p269_c.out" | cut -f2 | head -3 | tr '\n' '|')
  if [ -z "$p269_x" ] && grep -q "^ok$TAB" "$R269/good-$p269_c.out"; then pass "plan 269 self-check: a synthetic good $p269_c copy passes every document check"
  else fail "plan 269 self-check: a synthetic good $p269_c copy passes every document check: ${p269_x%|}"; fi
done

for p269_c in root row; do
  if [ "$p269_c" = root ]; then p269_a=$P269_ROOT_ANCHOR; p269_n="bullet"; else p269_a=$P269_ROW_ANCHOR; p269_n="row"; fi
  p269_inject "$R269/good-$p269_c.md" "$p269_a" " (kept 90 days)" "$R269/kept-$p269_c.md"
  p269_inject "$R269/good-$p269_c.md" "$p269_a" " Transcripts are outside the 90-day limit above." "$R269/limit-$p269_c.md"
  p269_inject "$R269/good-$p269_c.md" "$p269_a" " Captures are deleted automatically when a new session starts." "$R269/start-$p269_c.md"
  for p269_m in kept limit start nores; do
    p269_doc "$p269_m $p269_n copy" "$R269/$p269_m-$p269_c.md" "$p269_a" "$p269_c" > "$R269/$p269_m-$p269_c.out"
  done
  p269_expect_bad "$R269/kept-$p269_c.out" "docs: kept $p269_n copy still promises 'kept 90 days'" "a $p269_n copy with '(kept 90 days)' put back is reported"
  p269_expect_bad "$R269/limit-$p269_c.out" "docs: limit $p269_n copy still promises '90-day limit'" "a $p269_n copy with 'the 90-day limit' put back is reported"
  p269_expect_bad "$R269/start-$p269_c.out" "docs: start $p269_n copy still promises 'when a new session starts'" "a $p269_n copy with 'when a new session starts' put back is reported"
  p269_expect_bad "$R269/nores-$p269_c.out" "docs: nores $p269_n copy lacks 'resumed session'" "a $p269_n copy without 'resumed session' is reported"
done
p269_doc "duplicate bullet copy" "$R269/dup-root.md" "$P269_ROOT_ANCHOR" root > "$R269/dup-root.out"
p269_expect_bad "$R269/dup-root.out" "docs: duplicate bullet copy: found 2 lines starting" "a copy with the bullet twice is reported"
p269_doc "missing row copy" "$R269/none-row.md" "$P269_ROW_ANCHOR" row > "$R269/none-row.out"
p269_expect_bad "$R269/none-row.out" "docs: missing row copy: found 0 lines starting" "a copy without the Logs/ row is reported"

# ===========================================================================
# Plan 272: stream qualifying human turns for the Stop reminder.
#
# The first Stop command ($P272_CMD, read from $SETTINGS above) runs with
# bash -c, fed {"transcript_path": ...} on stdin, against synthetic JSONL in a
# directory under $T whose name contains a space. A qualifying turn is a record
# that capture-log.sh's last_user_text() predicate ($P272_PRED, extracted with
# sed above) would take. The reminder fires at the sixth qualifying record,
# once, with its text unchanged; every other case is silent with exit 0.
# The early-stop check needs jq 1.7 or later (jq 1.5's limit reads one item
# past the limit); on an older jq it prints NOT RUN and counts as nothing.
# ===========================================================================

P272="$T/p272 transcripts"
mkdir -p "$P272" || { echo "Could not create the plan 272 fixture directory."; exit 2; }
Q="'"
P272_REMIND="$(printf '\360\237\223\235') Meaningful session detected. Run /log-session if worth keeping."
P272_JQV=$(jq --version 2>/dev/null)
echo "NOTE: plan 272 runs on ${P272_JQV:-an unknown jq version}."

# Synthetic transcript records. H_* qualify; X_* are excluded by the hook.
H1='{"type":"user","message":{"role":"user","content":"first typed turn"}}'
H2='{"type":"user","message":{"role":"user","content":[{"type":"text","text":"second typed turn, as blocks"}]}}'
H3='{"type":"user","message":{"role":"user","content":"third typed turn"}}'
H4='{"type":"user","message":{"role":"user","content":"fourth typed turn"}}'
H5='{"type":"user","message":{"role":"user","content":"fifth typed turn"}}'
H6_STR='{"type":"user","message":{"role":"user","content":"sixth typed turn"}}'
H6_ARR='{"type":"user","message":{"role":"user","content":[{"type":"text","text":"sixth typed turn, as a block"}]}}'
H_3BLK='{"type":"user","message":{"role":"user","content":[{"type":"text","text":"one"},{"type":"text","text":"two"},{"type":"text","text":"three"}]}}'
H_IMG='{"type":"user","message":{"role":"user","content":[{"type":"image","source":{"type":"base64","media_type":"image/png","data":"iVBORw0KGgo="}}]}}'
X_TOOLRES='{"type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"toolu_01","content":"tool output"}]}}'
X_META='{"type":"user","isMeta":true,"message":{"role":"user","content":"injected skill body"}}'
X_COMPACT='{"type":"user","isCompactSummary":true,"message":{"role":"user","content":"compaction summary"}}'
X_SIDE='{"type":"user","isSidechain":true,"message":{"role":"user","content":"sub-agent prompt"}}'
X_TOPID='{"type":"user","tool_use_id":"toolu_02","message":{"role":"user","content":"string content with a top-level tool_use_id"}}'
X_MIXED='{"type":"user","message":{"role":"user","content":[{"type":"text","text":"text beside a tool result"},{"type":"tool_result","tool_use_id":"toolu_03","content":"tool output"}]}}'
X_NULL='{"type":"user","message":{"role":"user","content":null}}'
X_ASSIST='{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"assistant reply"}]}}'
N_STR='"a bare string"'
N_ARR='[1,2,3]'
N_NUM='42'
BAD='{"type":"user","message":{"role":"user","content":"truncated'
NOISE="$X_TOOLRES
$X_META
$X_TOOLRES
$X_COMPACT
$X_SIDE
$X_TOOLRES
$X_TOPID
$X_MIXED
$X_ASSIST"

# p272_file NAME LINE...: writes the lines as transcript NAME.jsonl in $P272.
p272_file() {
  pf_f="$P272/$1.jsonl"; shift
  printf '%s\n' "$@" > "$pf_f"
}
# p272_run STDIN: runs the first Stop command; sets P272_OUT (stdout and stderr) and P272_RC.
p272_run() {
  P272_OUT=$(printf '%s' "$1" | bash -c "$P272_CMD" 2>&1)
  P272_RC=$?
}
# p272_input NAME: prints the hook input naming transcript NAME.jsonl.
p272_input() {
  jq -cn --arg p "$P272/$1.jsonl" '{transcript_path: $p}'
}
p272_got() {
  printf 'exit %s, %s line(s): %s' "$P272_RC" "$(printf '%s' "$P272_OUT" | grep -c '')" "$(printf '%s' "$P272_OUT" | tr '\n' '|' | cut -c1-160)"
}
# p272_silent LABEL STDIN: passes when the command prints nothing and exits 0.
p272_silent() {
  p272_run "$2"
  if [ -z "$P272_OUT" ] && [ "$P272_RC" -eq 0 ]; then pass "plan 272 $1: silent, exit 0"
  else fail "plan 272 $1: wanted silence and exit 0, got $(p272_got)"; fi
}
# p272_once LABEL STDIN: passes when the command prints the reminder once and exits 0.
p272_once() {
  p272_run "$2"
  if [ "$P272_OUT" = "$P272_REMIND" ] && [ "$P272_RC" -eq 0 ]; then pass "plan 272 $1: exactly one unchanged reminder, exit 0"
  else fail "plan 272 $1: wanted exactly one unchanged reminder and exit 0, got $(p272_got)"; fi
}

# Command text: the shell around the count is kept; the count streams with jq -n.
P272_HEAD="TURNS=\$(jq -n ${Q}"
P272_TAIL="${Q} \"\$TP\" 2>/dev/null) && [ \"\${TURNS:-0}\" -gt 5 ] && echo ${Q}${P272_REMIND}${Q} || true"
case "$P272_CMD" in
  *"$P272_TAIL") pass "plan 272 command: the -gt 5 test, reminder text and trailing || true are unchanged" ;;
  *) fail "plan 272 command: the -gt 5 test, reminder text or trailing || true changed" ;;
esac
case "$P272_CMD" in
  *"$P272_HEAD"*"$P272_TAIL") pass "plan 272 command: the count reads the transcript with jq -n, not a slurp" ;;
  *) fail "plan 272 command: the count does not read the transcript with jq -n '<program>' \"\$TP\"" ;;
esac
case "$P272_CMD" in
  *"limit(6; inputs"*) pass "plan 272 command: the count stops at six with limit(6; inputs ...)" ;;
  *) fail "plan 272 command: the count has no limit(6; inputs ...), so it reads the whole transcript" ;;
esac

# The second Stop command, which runs capture-log.sh, stays byte for byte.
P272_CMD2_WANT='bash "$(if command -v cygpath >/dev/null 2>&1; then cygpath -u "${CLAUDE_PROJECT_DIR:-.}"; else echo "${CLAUDE_PROJECT_DIR:-.}"; fi)/.claude/hooks/capture-log.sh"'
P272_CMD2=$(jq -r '.hooks.Stop[0].hooks[1].command // empty' "$SETTINGS" 2>/dev/null)
if [ "$P272_CMD2" = "$P272_CMD2_WANT" ]; then pass "plan 272 second Stop command: unchanged"
else fail "plan 272 second Stop command: changed; now '$P272_CMD2'"; fi

# Five qualifying turns among many excluded records: below the threshold.
p272_file five-noisy "$H1" "$NOISE" "$H2" "$NOISE" "$H3" "$NOISE" "$H4" "$NOISE" "$H5" "$NOISE"
p272_silent "five human turns among tool results, meta, compaction summaries and sidechains" "$(p272_input five-noisy)"

# A sixth qualifying turn, as a string and as a text-block array.
p272_file six-str "$H1" "$NOISE" "$H2" "$NOISE" "$H3" "$H4" "$NOISE" "$H5" "$NOISE" "$H6_STR" "$NOISE"
p272_once "a sixth human turn as string content" "$(p272_input six-str)"
p272_file six-arr "$H1" "$NOISE" "$H2" "$NOISE" "$H3" "$H4" "$NOISE" "$H5" "$NOISE" "$H6_ARR"
p272_once "a sixth human turn as a text-block array" "$(p272_input six-arr)"
p272_file twelve "$H1" "$H2" "$H3" "$H4" "$H5" "$H6_STR" "$H1" "$H2" "$H3" "$H4" "$H5" "$H6_ARR"
p272_once "twelve human turns" "$(p272_input twelve)"

# Each exclusion alone as the would-be sixth turn.
p272_file ex-side "$H1" "$H2" "$H3" "$H4" "$H5" "$X_SIDE"
p272_silent "five human turns and an isSidechain record" "$(p272_input ex-side)"
p272_file ex-meta "$H1" "$H2" "$H3" "$H4" "$H5" "$X_META"
p272_silent "five human turns and an isMeta record" "$(p272_input ex-meta)"
p272_file ex-compact "$H1" "$H2" "$H3" "$H4" "$H5" "$X_COMPACT"
p272_silent "five human turns and an isCompactSummary record" "$(p272_input ex-compact)"
p272_file ex-topid "$H1" "$H2" "$H3" "$H4" "$H5" "$X_TOPID"
p272_silent "five human turns and a record with a top-level tool_use_id" "$(p272_input ex-topid)"
p272_file ex-mixed "$H1" "$H2" "$H3" "$H4" "$H5" "$X_MIXED"
p272_silent "five human turns and an array holding a text block and a tool_result" "$(p272_input ex-mixed)"

# Early stop: malformed JSON after the sixth turn is never read.
p272_file early "$H1" "$NOISE" "$H2" "$H3" "$H4" "$H5" "$H6_STR" "$BAD" "$H1"
P272_MM=$(printf '%s' "$P272_JQV" | sed -n 's/^jq-\([0-9][0-9]*\)\.\([0-9][0-9]*\).*/\1 \2/p')
P272_OLD=no
if [ -n "$P272_MM" ]; then
  set -- $P272_MM
  if [ "$1" -lt 1 ] || { [ "$1" -eq 1 ] && [ "$2" -lt 7 ]; }; then P272_OLD=yes; fi
fi
if [ "$P272_OLD" = yes ]; then
  echo "NOT RUN  plan 272 malformed JSON after the sixth human turn (needs jq 1.7 or later; this is $P272_JQV)"
else
  p272_once "malformed JSON after the sixth human turn (stops reading at six)" "$(p272_input early)"
fi

# Non-object lines are skipped, not fatal.
p272_file nonobj "$H1" "$H2" "$N_STR" "$H3" "$N_ARR" "$H4" "$N_NUM" "$H5" "$NOISE" "$H6_STR"
p272_once "a bare string, an array and a number before the sixth human turn" "$(p272_input nonobj)"

# Silent inputs.
: > "$P272/empty.jsonl"
p272_silent "zero-byte transcript" "$(p272_input empty)"
p272_silent "missing transcript file" "$(p272_input no-such-file)"
p272_silent "hook input without transcript_path" '{"session_id":"s272"}'
p272_silent "hook input that is not JSON" 'not json at all'
p272_file bad-before "$H1" "$H2" "$H3" "$H4" "$H5" "$BAD" "$H6_STR" "$H1"
p272_silent "malformed JSON after five human turns" "$(p272_input bad-before)"

# The unit is a qualifying record, not a text block or a physical line.
p272_file blocks "$H1" "$H2" "$H3" "$H4" "$H_3BLK"
p272_silent "five human turns, one of them three text blocks" "$(p272_input blocks)"
p272_file blocks6 "$H1" "$H2" "$H3" "$H4" "$H_3BLK" "$H6_STR"
p272_once "six human turns, one of them three text blocks" "$(p272_input blocks6)"
{ printf '%s\n' "$H1" "$H2" "$H3" "$H4"; printf '%s\n' "$H5" | jq '.'; } > "$P272/pretty.jsonl"
p272_silent "five human turns, one spread over several lines" "$(p272_input pretty)"

# Parity: each record qualifies under both the hook's predicate and the Stop
# count (six copies fire the reminder), or under neither.
P272_PAR_N=0
for p272_name in H6_STR H6_ARR H_3BLK H_IMG X_TOOLRES X_META X_COMPACT X_SIDE X_TOPID X_MIXED X_NULL X_ASSIST N_STR N_ARR N_NUM; do
  eval "p272_line=\$$p272_name"
  P272_PAR_N=$((P272_PAR_N + 1))
  printf '%s\n' "$p272_line" > "$P272/par-one.jsonl"
  if [ -n "$(jq -c "$P272_PRED" "$P272/par-one.jsonl" 2>/dev/null)" ]; then p272_h=yes; else p272_h=no; fi
  p272_file "par-$P272_PAR_N" "$p272_line" "$p272_line" "$p272_line" "$p272_line" "$p272_line" "$p272_line"
  p272_run "$(p272_input "par-$P272_PAR_N")"
  if [ "$P272_OUT" = "$P272_REMIND" ]; then p272_c=yes; else p272_c=no; fi
  if [ "$p272_h" = "$p272_c" ]; then pass "plan 272 parity $p272_name: hook predicate and Stop count agree ($p272_h)"
  else fail "plan 272 parity $p272_name: hook predicate says $p272_h, Stop count says $p272_c"; fi
done

if [ "$FAILS" -eq 0 ]; then
  echo "RESULT: PASS ($PASSES checks, sed legs: $LEGS)"
  exit 0
fi
echo "RESULT: FAIL ($FAILS failed, $PASSES passed, sed legs: $LEGS)"
exit 1
