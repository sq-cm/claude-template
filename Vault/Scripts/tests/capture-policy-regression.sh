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
# Exit 0 = every check passed, 1 = a check failed, 2 = a prerequisite is
# missing (not run, never a pass). Bash 3.2 safe.

set -u

HOOK="${CAPTURE_HOOK:-.claude/hooks/capture-log.sh}"
[ -f "$HOOK" ] || { echo "Cannot find $HOOK. Run this from the repo root."; exit 2; }
HOOK="$(cd "$(dirname "$HOOK")" && pwd)/$(basename "$HOOK")"
command -v jq >/dev/null 2>&1 || { echo "jq not found (the hook exits silently without it, so the hook leg cannot run)"; exit 2; }
command -v od >/dev/null 2>&1 || { echo "od not found (needed to generate synthetic session keys)"; exit 2; }
[ -r /dev/urandom ] || { echo "/dev/urandom is not readable (needed to generate synthetic session keys)"; exit 2; }

# The hook leg is isolated only while the hook takes its capture root from
# CLAUDE_PROJECT_DIR. If that changes, refuse to run it rather than let it
# write into (and prune) the live vault's captures.
if ! grep -qF 'DIR="${CLAUDE_PROJECT_DIR:-.}"' "$HOOK" || ! grep -qF 'CAP_ROOT="$DIR/Vault/Logs/Sessions/Captures"' "$HOOK"; then
  echo "The hook no longer takes its capture root from CLAUDE_PROJECT_DIR; refusing to run it outside an isolated directory."
  exit 2
fi

T=$(mktemp -d "${TMPDIR:-/tmp}/capture-policy-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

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

if [ "$FAILS" -eq 0 ]; then
  echo "RESULT: PASS ($PASSES checks, sed legs: $LEGS)"
  exit 0
fi
echo "RESULT: FAIL ($FAILS failed, $PASSES passed, sed legs: $LEGS)"
exit 1
