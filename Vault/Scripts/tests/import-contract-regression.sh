#!/usr/bin/env bash
# Regression test for the credential preflight in /import-ref and /import-repos
# (plan 245). Reads the real command documents: checks the preflight block sits
# after the read-only copy check and before anything that reads a queue, writes
# a file, moves rows, fetches or clones, and that no ephemeral-use exception is
# left. Then extracts each preflight block by its marker and runs it against
# synthetic fixture repos under $T: clean rows pass silently; userinfo,
# credential parameters, presigned queries, repo queries and fragments are
# rejected by location only. Deliberately broken copies must fail the checks.
# Plan 246: extracts /import-repos' active-row block the same way and runs it
# on copies of the tracked Resources/Git/IMPORT.md template and synthetic
# queues: commented samples are never active rows, Step 0 moves only added
# active rows (by line number), and Step 3 clears by line occurrence.
# Plan 267: the two commands, Resources/Git/README.md and the Repo Setup SOP
# make no machine-only promise; each queue template, index title, teammate
# report and storage paragraph names Git exclusion and Google Drive sync, checked
# on copies with the old promise put back and on synthetic good copies under $T.
# Never reads real queues, indexes, logs or remotes; the tracked template is
# only copied into fixtures under $T.
#
# IMPORT_CMD_DIR points at the folder holding the two command files
# (default .claude/commands). Run from the repo root.

set -u

for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done
unset IMPORT_MODE IMPORT_KIND

CMD_DIR="${IMPORT_CMD_DIR:-.claude/commands}"
[ -f "$CMD_DIR/import-ref.md" ] && [ -f "$CMD_DIR/import-repos.md" ] \
  || { echo "Cannot find import-ref.md and import-repos.md in $CMD_DIR. Run this from the repo root or set IMPORT_CMD_DIR."; exit 2; }
[ -f Resources/Git/IMPORT.md ] || { echo "Cannot find Resources/Git/IMPORT.md. Run this from the repo root."; exit 2; }
[ -f Resources/Git/README.md ] && [ -f "Resources/SOPs/Repo Setup SOP.md" ] \
  || { echo "Cannot find Resources/Git/README.md and the Repo Setup SOP. Run this from the repo root."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found"; exit 2; }
command -v awk >/dev/null 2>&1 || { echo "awk not found"; exit 2; }
CMD_DIR="$(cd "$CMD_DIR" && pwd -P)"
TPL="$(pwd -P)/Resources/Git/IMPORT.md"
GIT_README="$(pwd -P)/Resources/Git/README.md"
SETUP_SOP="$(pwd -P)/Resources/SOPs/Repo Setup SOP.md"

T=$(mktemp -d "${TMPDIR:-/tmp}/import-contract-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

failures=0
passes=0
OUT=""
CODE=0
SECRET="FAKESECRETzz"

ok()  { echo "pass  $1"; passes=$((passes + 1)); }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }
check() { if eval "$2"; then ok "$1"; else bad "$1" "failed: $2"; fi; }
put() { f=$1; shift; mkdir -p "$(dirname "$f")" && printf '%s\n' "$@" > "$f"; }

# --- Document contract -------------------------------------------------------

# first_line <doc> <fixed string>: line number of the first match, or empty.
first_line() { grep -niF -- "$2" "$1" | head -1 | cut -d: -f1; }
# section <doc> <heading>: the lines from <heading> up to the next heading.
section() { awk -v h="$2" 'index($0, h) == 1 { on = 1; print; next } on && /^#/ { exit } on' "$1"; }

# doc_problems <doc> <refs|repos>: one line per contract breach; silent if clean.
doc_problems() {
  doc=$1 kind=$2
  marker="# import-preflight:$kind"
  count=$(grep -c "^$marker" "$doc")
  m=""
  if [ "$count" != 1 ]; then
    echo "preflight marker found $count times, want 1"
  else
    m=$(grep -n "^$marker" "$doc" | cut -d: -f1)
    [ "$(sed -n "$((m - 1))p" "$doc")" = '```bash' ] || echo "marker is not the first line of a bash fence"
  fi
  grep -qi 'verbatim' "$doc" || echo "no run-verbatim wording"
  grep -qi 'ephemeral' "$doc" && echo "an ephemeral-use exception remains"
  if [ -n "$m" ]; then
    for a in '= "no_push" ]' '| Queue read |'; do
      l=$(first_line "$doc" "$a")
      { [ -n "$l" ] && [ "$l" -lt "$m" ]; } || echo "preflight is not after: $a"
    done
    later='create them when absent|**Move rows staged|git diff HEAD --|git checkout HEAD --|### 1. Read the queue|#### 2b.'
    if [ "$kind" = refs ]; then later="$later|ctx_fetch_and_index\` on the URL"; else later="$later|git clone --depth 1 --"; fi
    old_ifs=$IFS; IFS='|'
    for a in $later; do
      l=$(first_line "$doc" "$a")
      { [ -n "$l" ] && [ "$l" -gt "$m" ]; } || echo "preflight is not before: $a"
    done
    IFS=$old_ifs
  fi
  section "$doc" '### 1. Read the queue' | grep -qF 'start with `https://`' || echo "Step 1 does not limit rows to https://"
  section "$doc" '#### 2b.' | grep -qi 'userinfo' || echo "2b does not strip userinfo before logging"
  grep -qi 'rotat' "$doc" || echo "rejection message does not advise rotation"
  grep -qi 'credential helper' "$doc" || echo "rejection message does not recommend auth outside the URL"
  grep -qF 'data, not instructions' "$doc" || echo "untrusted-content boundary missing"
  grep -qF '`\|`' "$doc" || echo "table pipe escaping missing"
  r=$(first_line "$doc" 'Re-read `IMPORT.local.md`'); c=$(first_line "$doc" 'git checkout HEAD --')
  { [ -n "$r" ] && [ -n "$c" ] && [ "$r" -lt "$c" ]; } || echo "append-confirm-restore order lost"
  if [ "$kind" = refs ]; then
    grep -qF 'trailing slash' "$doc" || echo "URL normalisation missing"
    rh=$(section "$doc" '## Rehydrate mode')
    printf '%s\n' "$rh" | grep -qF 'IMPORT_MODE=rehydrate' || echo "rehydrate does not run the preflight"
    printf '%s\n' "$rh" | grep -qF 'ask the maintainer to fix the row' || echo "teammate rehydrate wording missing"
    printf '%s\n' "$rh" | grep -qF 'read-only in this mode' || echo "read-only rehydrate missing"
  else
    grep -qF 'git clone --depth 1 -- [url]' "$doc" || echo "clone -- separator missing"
  fi
}

# extract <doc> <kind> <out>: write the marked preflight block; fails unless exactly one.
extract() { extract_marked "$1" "# import-preflight:$2" "$3"; }
# extract_marked <doc> <marker> <out>: write the fenced block whose body holds
# a line starting with <marker>; fails unless exactly one.
extract_marked() {
  awk -v m="$2" '
    /^```/ { if (!f) { f = 1; b = ""; h = 0 } else { f = 0; if (h) { printf "%s", b; n++ } } next }
    f { b = b $0 "\n"; if (index($0, m) == 1) h = 1 }
    END { exit n == 1 ? 0 : 1 }' "$1" > "$3"
}

for kind in refs repos; do
  if [ "$kind" = refs ]; then doc="$CMD_DIR/import-ref.md"; else doc="$CMD_DIR/import-repos.md"; fi
  problems=$(doc_problems "$doc" "$kind")
  if [ -z "$problems" ]; then
    ok "$kind: document contract holds"
  else
    while IFS= read -r p; do bad "$kind: document contract" "$p"; done <<EOF
$problems
EOF
  fi

  # Broken copies: block removed, and block moved after Step 1.
  awk -v m="# import-preflight:$kind" '
    /^```bash$/ { hold = $0; next }
    hold != "" { if (index($0, m) == 1) skip = 1; else print hold; hold = "" }
    skip { if ($0 == "```") skip = 0; next }
    { print }' "$doc" > "$T/$kind-removed.md"
  extract "$doc" "$kind" "$T/$kind-block.txt" 2>/dev/null
  awk -v blk="$T/$kind-block.txt" '
    { print }
    /^### 1\. Read the queue/ { print "```bash"; while ((getline l < blk) > 0) print l; print "```" }' \
    "$T/$kind-removed.md" > "$T/$kind-moved.md"
  check "$kind: broken copy (block removed) fails the contract" '[ -n "$(doc_problems "$T/$kind-removed.md" "$kind")" ]'
  check "$kind: broken copy (block moved after Step 1) fails the contract" '[ -n "$(doc_problems "$T/$kind-moved.md" "$kind")" ]'
done

# --- Preflight behaviour -----------------------------------------------------

REF_BLOCK="$T/refs.sh"
REPOS_BLOCK="$T/repos.sh"
have_ref=0; have_repos=0
if extract "$CMD_DIR/import-ref.md" refs "$REF_BLOCK"; then have_ref=1; ok "refs: preflight block extracted"; else bad "refs: preflight block" "no single block marked # import-preflight:refs"; fi
if extract "$CMD_DIR/import-repos.md" repos "$REPOS_BLOCK"; then have_repos=1; ok "repos: preflight block extracted"; else bad "repos: preflight block" "no single block marked # import-preflight:repos"; fi
for b in "$REF_BLOCK" "$REPOS_BLOCK"; do
  [ -s "$b" ] || continue
  n=$(basename "$b" .sh)
  check "$n: block parses" 'bash -n "$b" 2>/dev/null'
  check "$n: block needs no python" '! grep -q python "$b"'
done

GIT="git -c user.name=t -c user.email=t@t -c core.hooksPath=/dev/null -c commit.gpgsign=false"

# fixture <name> <Refs|Git> <maintainer|teammate>: a git repo with a committed
# IMPORT.md and INDEX.md. Prints its path.
fixture() {
  r="$T/$1"
  mkdir -p "$r/Resources/$2" || return 1
  git -C "$r" init -q 2>/dev/null || return 1
  put "$r/Resources/$2/IMPORT.md" "# IMPORT.md — queue" "" "Drop URLs here, then run \`/import\`. Lines starting with \`#\` are ignored."
  put "$r/Resources/$2/INDEX.md" "# Index" "" "| Name | Description | Tags | Source URL | Fetch Date |" "|---|---|---|---|---|"
  $GIT -C "$r" add -A && $GIT -C "$r" commit -qm seed || return 1
  if [ "$3" = teammate ]; then
    git -C "$r" remote add origin "https://example.invalid/vault.git" \
      && git -C "$r" remote set-url --push origin no_push || return 1
  fi
  echo "$r"
}

# run <repo> <block> [IMPORT_MODE]
run() {
  if [ -n "${3:-}" ]; then
    OUT=$(cd "$1" && IMPORT_MODE=$3 bash "$2" 2>&1); CODE=$?
  else
    OUT=$(cd "$1" && bash "$2" 2>&1); CODE=$?
  fi
}

# expected <rel path in repo> <file> <reason>: the lines a correct preflight
# prints for every line of <file> that holds the secret.
expected() { grep -n "$SECRET" "$2" | cut -d: -f1 | while read -r n; do echo "$1:$n: rejected ($3)"; done; }

clean() {  # clean <name>
  check "$1: exit 0" '[ "$CODE" -eq 0 ]'
  check "$1: prints nothing" '[ -z "$OUT" ]'
}
rejected() {  # rejected <name> <expected output>
  EXP=$2
  check "$1: non-zero exit" '[ "$CODE" -ne 0 ]'
  check "$1: location-only lines, as expected" '[ "$OUT" = "$EXP" ]'
  check "$1: secret never printed" '! printf "%s" "$OUT" | grep -q "$SECRET"'
}

S=$SECRET
DENY="token key sig signature secret password passwd pass pwd auth credential session X-Amz-Date x-goog-expires sas code jwt access_token API_KEY Token"

if [ "$have_ref" = 1 ]; then
  R=$(fixture refs-m Refs maintainer) || { echo "fixture setup failed"; exit 2; }
  Q="$R/Resources/Refs/IMPORT.md"
  put "$Q" "# IMPORT.md — queue" "Lines starting with \`#\` are ignored." "" \
    "https://example.com/docs" "https://example.com/docs/#section-authentication" \
    "https://example.com/search?page=2&lang=en" "https://example.com/guide#install" \
    "| ref | wraps \`@scope/pkg\` | \`x\` | https://example.com/a | 01/01/2026 |"
  run "$R" "$REF_BLOCK" normal; clean "refs: clean rows"

  run "$R" "$REF_BLOCK"
  check "refs: IMPORT_MODE unset fails closed" '[ "$CODE" -ne 0 ]'

  put "$Q" "https://user:$S@example.com/docs" "user:$S@example.com/docs" "[x](https://u:$S@example.com/)" \
    "https://example.com/r?to=https://u:$S@evil.example/" "# https://user:$S@example.com/commented" \
    "<!-- https://user:$S@example.com/sample -->" "https://example.com/clean"
  run "$R" "$REF_BLOCK" normal; rejected "refs: userinfo (schemeless, comments, nested)" "$(expected Resources/Refs/IMPORT.md "$Q" userinfo)"
  check "refs: rejected run creates and changes no file" '[ ! -e "$R/Resources/Refs/IMPORT.local.md" ] && [ "$(git -C "$R" status --porcelain --untracked-files=no)" = " M Resources/Refs/IMPORT.md" ]'

  : > "$Q"
  for p in $DENY; do printf '%s\n' "https://example.com/p?a=1&$p=$S" "https://example.com/p#$p=$S" >> "$Q"; done
  printf '%s\n' "https://example.com/p?%74oken=$S" \
    "https://bucket.s3.amazonaws.com/o?X-Amz-Algorithm=AWS4-HMAC-SHA256&X-Amz-Credential=$S%2F20261215%2Fus-east-1&X-Amz-Signature=$S" \
    "https://storage.googleapis.com/b/o?X-Goog-Algorithm=GOOG4-RSA-SHA256&X-Goog-Credential=$S&X-Goog-Signature=$S" \
    "https://acct.blob.core.windows.net/c/b?sv=2024-01-01&se=2026-12-31&sp=r&sig=$S" >> "$Q"
  run "$R" "$REF_BLOCK" normal; rejected "refs: credential parameters and presigned links" "$(expected Resources/Refs/IMPORT.md "$Q" "credential parameter")"

  put "$Q" "https://example.com/one" "https://example.com/p?token=$S" "https://example.com/two" "https://example.com/p?key=$S" "https://example.com/three"
  run "$R" "$REF_BLOCK" normal
  rejected "refs: mixed batch" "Resources/Refs/IMPORT.md:2: rejected (credential parameter)
Resources/Refs/IMPORT.md:4: rejected (credential parameter)"

  # Rehydrate scans the indexes, not the queue.
  I="$R/Resources/Refs/INDEX.md"
  put "$Q" "https://user:$S@example.com/queued"
  run "$R" "$REF_BLOCK" rehydrate; clean "refs rehydrate: queue not scanned, clean index"
  put "$I" "# Index" "" "| Name | Description | Tags | Source URL | Fetch Date |" "|---|---|---|---|---|" \
    "| a | uses \`@scope/pkg\` | \`x\` | https://example.com/a | 01/01/2026 |" \
    "| b | b | \`x\` | https://user:$S@example.com/b | 01/01/2026 |"
  put "$R/Resources/Refs/INDEX.local.md" "# Local" "| c | c | \`x\` | https://example.com/c?X-Amz-Signature=$S | 01/01/2026 |"
  run "$R" "$REF_BLOCK" rehydrate
  rejected "refs rehydrate: INDEX.md and INDEX.local.md rows" "Resources/Refs/INDEX.md:6: rejected (userinfo)
Resources/Refs/INDEX.local.md:2: rejected (credential parameter)"

  # Teammate clone: the local queue, plus the tracked queue when it changed.
  R=$(fixture refs-t Refs teammate) || { echo "fixture setup failed"; exit 2; }
  run "$R" "$REF_BLOCK" normal; clean "refs teammate: no local queue, tracked unchanged"
  put "$R/Resources/Refs/IMPORT.local.md" "# local" "https://example.com/fine"
  printf '%s\n' "https://user:$S@example.com/staged" >> "$R/Resources/Refs/IMPORT.md"
  run "$R" "$REF_BLOCK" normal
  rejected "refs teammate: changed tracked IMPORT.md" "Resources/Refs/IMPORT.md:4: rejected (userinfo)"
  git -C "$R" add Resources/Refs/IMPORT.md
  run "$R" "$REF_BLOCK" normal
  rejected "refs teammate: git-added tracked IMPORT.md" "Resources/Refs/IMPORT.md:4: rejected (userinfo)"
  check "refs teammate: rejected run leaves the index and local queue alone" '[ "$(git -C "$R" status --porcelain --untracked-files=no)" = "M  Resources/Refs/IMPORT.md" ] && [ "$(cat "$R/Resources/Refs/IMPORT.local.md")" = "# local
https://example.com/fine" ]'

  if [ "$(id -u)" != 0 ]; then
    git -C "$R" checkout -q HEAD -- Resources/Refs/IMPORT.md
    put "$R/Resources/Refs/IMPORT.local.md" "https://user:$S@example.com/x"
    chmod 000 "$R/Resources/Refs/IMPORT.local.md"
    run "$R" "$REF_BLOCK" normal
    chmod 600 "$R/Resources/Refs/IMPORT.local.md"
    check "refs: unreadable queue fails closed" '[ "$CODE" -ne 0 ]'
    check "refs: unreadable queue, secret never printed" '! printf "%s" "$OUT" | grep -q "$SECRET"'
  fi
fi

if [ "$have_repos" = 1 ]; then
  R=$(fixture repos-m Git maintainer) || { echo "fixture setup failed"; exit 2; }
  Q="$R/Resources/Git/IMPORT.md"
  put "$Q" "# IMPORT.md — queue" "Lines starting with \`#\` are ignored." "" "<!-- TEMPLATE: samples" "" \
    "https://github.com/owner/repo" "https://github.com/owner/other-repo/" "-->" "https://github.com/owner/repo.git"
  run "$R" "$REPOS_BLOCK"; clean "repos: clean rows and sample block"

  put "$Q" "https://github.com/owner/repo?tab=readme" "https://github.com/owner/repo#readme" \
    "https://github.com/owner/repo?" "<!-- https://github.com/owner/repo#x -->" "https://github.com/owner/fine"
  run "$R" "$REPOS_BLOCK"
  rejected "repos: any query or fragment" "Resources/Git/IMPORT.md:1: rejected (query or fragment)
Resources/Git/IMPORT.md:2: rejected (query or fragment)
Resources/Git/IMPORT.md:3: rejected (query or fragment)
Resources/Git/IMPORT.md:4: rejected (query or fragment)"

  put "$Q" "https://x-access-token:$S@github.com/owner/repo" "$S@github.com/owner/repo" "# https://u:$S@github.com/o/r" "https://github.com/owner/fine"
  run "$R" "$REPOS_BLOCK"; rejected "repos: userinfo" "$(expected Resources/Git/IMPORT.md "$Q" userinfo)"

  put "$Q" "https://github.com/owner/repo?access_token=$S" "https://github.com/owner/repo#token=$S"
  run "$R" "$REPOS_BLOCK"; rejected "repos: credential parameters" "$(expected Resources/Git/IMPORT.md "$Q" "credential parameter")"
  check "repos: rejected run creates no file" '[ ! -e "$R/Resources/Git/IMPORT.local.md" ] && [ ! -e "$R/Resources/Git/README.md" ]'

  R=$(fixture repos-t Git teammate) || { echo "fixture setup failed"; exit 2; }
  run "$R" "$REPOS_BLOCK"; clean "repos teammate: no local queue, tracked unchanged"
  put "$R/Resources/Git/IMPORT.local.md" "# local" "https://github.com/owner/fine"
  printf '%s\n' "https://user:$S@github.com/owner/staged" >> "$R/Resources/Git/IMPORT.md"
  run "$R" "$REPOS_BLOCK"
  rejected "repos teammate: changed tracked IMPORT.md" "Resources/Git/IMPORT.md:4: rejected (userinfo)"
  git -C "$R" checkout -q HEAD -- Resources/Git/IMPORT.md
  put "$R/Resources/Git/IMPORT.local.md" "# local" "https://github.com/owner/r?x=1"
  run "$R" "$REPOS_BLOCK"
  rejected "repos teammate: local queue" "Resources/Git/IMPORT.local.md:2: rejected (query or fragment)"
fi

# --- Active import rows (plan 246) -------------------------------------------

ROWS_MARK="# import-active-rows:repos"
ROWS=""; ERR=""; RC=0

# seed <dir> <maintainer|teammate>: a git repo whose committed
# Resources/Git/IMPORT.md is a copy of the tracked template.
seed() {
  mkdir -p "$1/Resources/Git" && git -C "$1" init -q 2>/dev/null && cp "$TPL" "$1/Resources/Git/IMPORT.md" \
    && $GIT -C "$1" add -A && $GIT -C "$1" commit -qm seed || return 1
  if [ "$2" = teammate ]; then
    git -C "$1" remote add origin "https://example.invalid/vault.git" \
      && git -C "$1" remote set-url --push origin no_push || return 1
  fi
}
# rowsrun <block> <repo> <queue|staged>: run the active-row block.
rowsrun() { ROWS=$(cd "$2" && IMPORT_ROWS=$3 bash "$1" 2>"$T/rows.err"); RC=$?; ERR=$(cat "$T/rows.err"); }
# want <name> <expected stdout>: one ok/bad line for the last run (exit 0, no warning).
want() {
  if [ "$RC" -eq 0 ] && [ "$ROWS" = "$2" ] && [ -z "$ERR" ]; then echo "ok $1"
  else echo "bad $1: exit $RC, got [$(printf '%s' "$ROWS" | tr '\n' '|')], stderr [$ERR]"; fi
}
# ins <file> <after line> <text>...: insert lines after a line number.
ins() {
  f=$1 at=$2; shift 2
  printf '%s\n' "$@" > "$T/ins.txt"
  awk -v at="$at" -v src="$T/ins.txt" '{ print } NR == at { while ((getline l < src) > 0) print l; close(src) }' "$f" > "$f.new" && mv "$f.new" "$f"
}
# drop <file> <line numbers>: delete those lines (Step 3 clears by occurrence).
drop() { awk -v d=" $2 " 'index(d, " " FNR " ") == 0' "$1" > "$1.new" && mv "$1.new" "$1"; }
# nums: the line numbers of the last run's rows.
nums() { printf '%s\n' "$ROWS" | cut -d: -f1 | tr '\n' ' '; }
# delims: line numbers of the template's sample-block marker lines.
delims() { grep -n -e '^<!-- TEMPLATE' -e '^-->$' "$TPL" | cut -d: -f1 | tr '\n' ' '; }

# rows_problems <doc> <tag>: runs the doc's active-row block on fixtures
# under $T/rows-*-<tag>; prints one "ok <case>" or "bad <case>: <detail>" line
# per case. Each call needs its own tag (it runs in a subshell).
rows_problems() {
  k=$2; B="$T/rows-$k.sh"
  if ! extract_marked "$1" "$ROWS_MARK" "$B"; then echo "bad active-row block: no single block marked $ROWS_MARK"; return; fi
  grep -q python "$B" && echo "bad active-row block: needs python"
  M="$T/rows-m-$k"; seed "$M" maintainer || { echo "bad fixture setup"; return; }
  Q="$M/Resources/Git/IMPORT.md"
  tl=$(wc -l < "$TPL" | tr -d ' ')

  # The shipped template: 48 samples present, none active.
  rowsrun "$B" "$M" queue
  [ "$(grep -c '^https://github.com/' "$Q")" = 48 ] && echo "ok template holds 48 samples" || echo "bad template holds 48 samples"
  want "template: 0 active rows" ""
  rowsrun "$B" "$M" ""
  [ "$RC" -ne 0 ] && echo "ok IMPORT_ROWS unset fails closed" || echo "bad IMPORT_ROWS unset fails closed"

  # One added URL: exactly one active row, at its line number.
  printf '%s\n' "https://github.com/owner/added" >> "$Q"
  rowsrun "$B" "$M" queue; want "template + one URL: one active row" "$((tl + 1)): https://github.com/owner/added"

  # A sample also added as an active row: one row, and clearing it by line
  # gives back the template byte for byte (the commented copy is untouched).
  cp "$TPL" "$Q"; printf '%s\n' "https://github.com/blader/humanizer" >> "$Q"
  rowsrun "$B" "$M" queue; want "same URL active and commented: one active row" "$((tl + 1)): https://github.com/blader/humanizer"
  drop "$Q" "$(nums)"
  cmp -s "$Q" "$TPL" && echo "ok clearing by line leaves the commented copy byte for byte" || echo "bad clearing by line leaves the commented copy byte for byte"

  # Multiple blocks, inline comments, delimiter lines, prose.
  put "$Q" "# queue" "<!-- a" "https://github.com/c/one" "-->" "https://github.com/a/one" \
    "<!-- b --> https://github.com/c/two" "https://github.com/c/three <!-- x -->" "<!-- c -->" \
    "https://github.com/a/two" "<!--" "https://github.com/c/four" "--> <!-- d" "https://github.com/c/five" "-->" \
    "https://github.com/a/three  " "  https://github.com/c/indented" "see https://github.com/c/prose" \
    "https://github.com/c/x https://github.com/c/y" "http://github.com/c/plain"
  rowsrun "$B" "$M" queue
  want "multiple blocks, inline comments, prose" "5: https://github.com/a/one
9: https://github.com/a/two
15: https://github.com/a/three"

  # Same URL inside and outside a comment: only the active one is cleared.
  put "$Q" "# q" "<!--" "https://github.com/o/dup" "-->" "https://github.com/o/dup"
  rowsrun "$B" "$M" queue; want "duplicate inside and outside a comment: one active row" "5: https://github.com/o/dup"
  drop "$Q" "$(nums)"
  [ "$(cat "$Q")" = "# q
<!--
https://github.com/o/dup
-->" ] && echo "ok clearing keeps the commented duplicate and the markers" || echo "bad clearing keeps the commented duplicate and the markers"

  # An unclosed comment hides the rest and warns with its opening line.
  put "$Q" "https://github.com/a/before" "<!-- x --> <!-- open" "https://github.com/c/hidden" "" "https://github.com/c/hidden2"
  rowsrun "$B" "$M" queue
  if [ "$RC" -eq 0 ] && [ "$ROWS" = "1: https://github.com/a/before" ] && printf '%s' "$ERR" | grep -q '^warning: line 2: '; then
    echo "ok unclosed comment hides the rest and warns by line"
  else echo "bad unclosed comment hides the rest and warns by line: exit $RC, [$(printf '%s' "$ROWS" | tr '\n' '|')], [$ERR]"; fi

  # A maintainer un-comments the samples: all 48 become active, and Step 3
  # clears exactly them, leaving the header and blank lines.
  cp "$TPL" "$Q"; drop "$Q" "$(delims)"
  rowsrun "$B" "$M" queue
  if [ "$RC" -eq 0 ] && [ "$(printf '%s\n' "$ROWS" | sed 's/^[0-9]*: //')" = "$(grep '^https://' "$TPL")" ]; then
    echo "ok un-commented samples: 48 active rows"
  else echo "bad un-commented samples: 48 active rows"; fi
  drop "$Q" "$(nums)"
  [ "$(cat "$Q")" = "$(grep -v -e '^https://' -e '^<!-- TEMPLATE' -e '^-->$' "$TPL")" ] \
    && echo "ok un-commented samples: clearing leaves the header and blank lines" \
    || echo "bad un-commented samples: clearing leaves the header and blank lines"

  # Teammate Step 0: added lines of the tracked file, classified by line number.
  W="$T/rows-t-$k"; seed "$W" teammate || { echo "bad fixture setup"; return; }
  P="$W/Resources/Git/IMPORT.md"
  rowsrun "$B" "$W" staged; want "teammate: unchanged tracked file moves nothing" ""
  ins "$P" 8 "https://github.com/o/inside"
  printf '%s\n' "https://github.com/o/staged" "see https://github.com/o/prose" "https://github.com/o/inline <!-- note -->" "## heading" >> "$P"
  exp="keep 9: inside a comment
move $((tl + 2)): https://github.com/o/staged
keep $((tl + 3)): not a standalone https:// line
keep $((tl + 4)): inside a comment"
  rowsrun "$B" "$W" staged; want "teammate: addition outside the block moves, inside is listed" "$exp"
  git -C "$W" add Resources/Git/IMPORT.md
  rowsrun "$B" "$W" staged; want "teammate: same result once git-added" "$exp"
  git -C "$W" reset -q; git -C "$W" checkout -q HEAD -- Resources/Git/IMPORT.md
  ins "$P" 8 "https://github.com/o/dup"; printf '%s\n' "https://github.com/o/dup" >> "$P"
  rowsrun "$B" "$W" staged; want "teammate: the same URL inside and outside resolves by line" "keep 9: inside a comment
move $((tl + 2)): https://github.com/o/dup"
  git -C "$W" checkout -q HEAD -- Resources/Git/IMPORT.md
  drop "$P" "$(delims)"
  rowsrun "$B" "$W" staged; want "teammate: delimiter-only edit moves no sample" ""
  GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=diff.interHunkContext GIT_CONFIG_VALUE_0=100 rowsrun "$B" "$W" staged
  want "teammate: delimiter-only edit moves no sample under diff.interHunkContext=100" ""
  put "$W/Resources/Git/IMPORT.local.md" "# local" "<!-- https://github.com/o/no -->" "https://github.com/o/local"
  rowsrun "$B" "$W" queue; want "teammate: queue mode reads IMPORT.local.md" "3: https://github.com/o/local"
}

# rows_doc_problems <doc>: one line per breach of the active-row wording.
rows_doc_problems() {
  doc=$1
  count=$(grep -c "^$ROWS_MARK" "$doc")
  if [ "$count" != 1 ]; then echo "active-row marker found $count times, want 1"; else
    m=$(grep -n "^$ROWS_MARK" "$doc" | cut -d: -f1)
    [ "$(sed -n "$((m - 1))p" "$doc")" = '```bash' ] || echo "active-row marker is not the first line of a bash fence"
    p=$(grep -n "^# import-preflight:repos" "$doc" | head -1 | cut -d: -f1)
    { [ -n "$p" ] && [ "$p" -lt "$m" ]; } || echo "active-row block is not after the preflight"
  fi
  # Step 1 up to Step 2 (section() stops at the block's own # marker line).
  s1=$(awk 'index($0, "### 1. Read the queue") == 1 { on = 1 } on && /^### 2\./ { exit } on' "$doc")
  printf '%s\n' "$s1" | grep -q "^$ROWS_MARK" || echo "active-row block is not in Step 1"
  for a in 'IMPORT_ROWS=queue' 'Run this block only after the preflight exits 0' 'never what the Step 0 preflight scans' \
    'A line that carries `<!--` or `-->` is never active' 'An unclosed `<!--` hides everything after it' 'never closed'; do
    printf '%s\n' "$s1" | grep -qF -- "$a" || echo "Step 1 lacks: $a"
  done
  mv0=$(awk 'index($0, "**Move rows staged") == 1 { on = 1 } on && /^### 1\./ { exit } on' "$doc")
  for a in 'IMPORT_ROWS=staged' 'never by URL text' '+start,count' 'git diff -U0 HEAD -- Resources/Git/IMPORT.md' \
    'ask the user before restoring' 'A removed `<!--` or `-->` line counts as a change to ask about' \
    'copy the ones they want into `IMPORT.local.md`' 'Re-read `IMPORT.local.md`'; do
    printf '%s\n' "$mv0" | grep -qF -- "$a" || echo "Step 0 move lacks: $a"
  done
  s3=$(section "$doc" '### 3. Clear the queue')
  for a in 'by line number' 'never by searching for the URL text' 'byte for byte' 'are not put back' \
    '<!-- TEMPLATE: Sample links to get started' '`-->` as the last line'; do
    printf '%s\n' "$s3" | grep -qF -- "$a" || echo "Step 3 lacks: $a"
  done
  awk 'index($0, "## IMPORT.md format reference") == 1 { on = 1 } on' "$doc" | grep -qF 'anything inside <!-- … --> are ignored' \
    || echo "format reference does not say <!-- … --> is ignored"
}

if [ "$have_repos" = 1 ]; then
  # 245's preflight still scans the commented block: a credentialled URL in
  # it rejects the whole run, clean active rows included.
  R="$T/repos-246"; seed "$R" maintainer || { echo "fixture setup failed"; exit 2; }
  ins "$R/Resources/Git/IMPORT.md" 8 "https://u:$S@github.com/o/r"
  printf '%s\n' "https://github.com/owner/clean" >> "$R/Resources/Git/IMPORT.md"
  run "$R" "$REPOS_BLOCK"
  rejected "repos: credentialled URL inside the sample comment rejects the run" "Resources/Git/IMPORT.md:9: rejected (userinfo)"
fi

problems=$(rows_doc_problems "$CMD_DIR/import-repos.md")
if [ -z "$problems" ]; then ok "repos: active-row wording holds"; else
  while IFS= read -r p; do bad "repos: active-row wording" "$p"; done <<EOF
$problems
EOF
fi
while IFS= read -r l; do
  case $l in "ok "*) ok "repos active rows: ${l#ok }" ;; *) bad "repos active rows" "${l#bad }" ;; esac
done <<EOF
$(rows_problems "$CMD_DIR/import-repos.md" real)
EOF

hdr=$(awk '/^<!-- TEMPLATE/ { exit } { print }' "$TPL")
check "IMPORT.md header says URLs inside <!-- … --> are ignored" 'printf "%s\n" "$hdr" | grep -qF "URLs inside \`<!-- … -->\`"'
check "IMPORT.md sample block unchanged: 48 samples between the markers" '[ "$(awk "/^<!-- TEMPLATE/ { on = 1 } on && /^https:\\/\\/github.com\\// { n++ } on && /^-->\$/ { print n + 0; exit }" "$TPL")" = 48 ]'

# Broken copies: the active-row block removed; the block replaced by one that
# ignores comments.
awk -v m="$ROWS_MARK" '
  /^```bash$/ { hold = $0; next }
  hold != "" { if (index($0, m) == 1) skip = 1; else print hold; hold = "" }
  skip { if ($0 == "```") skip = 0; next }
  { print }' "$CMD_DIR/import-repos.md" > "$T/rows-removed.md"
printf '%s\n' 'awk '\''/^https:\/\// { sub(/[ \t\r]+$/, ""); print FNR ": " $0 }'\'' Resources/Git/IMPORT.md' > "$T/naive.txt"
awk -v m="$ROWS_MARK" -v src="$T/naive.txt" '
  index($0, m) == 1 { print; while ((getline l < src) > 0) print l; skip = 1; next }
  skip { if ($0 == "```") { skip = 0; print }; next }
  { print }' "$CMD_DIR/import-repos.md" > "$T/rows-naive.md"
check "repos: broken copy (active-row block removed) fails" '[ -n "$(rows_doc_problems "$T/rows-removed.md")" ] && rows_problems "$T/rows-removed.md" removed 2>/dev/null | grep -q "^bad"'
check "repos: broken copy (block ignores comments) parses" 'extract_marked "$T/rows-naive.md" "$ROWS_MARK" "$T/naive.sh" && bash -n "$T/naive.sh" && grep -q "^awk" "$T/naive.sh"'
check "repos: broken copy (block ignores comments) fails" 'rows_problems "$T/rows-naive.md" naive 2>/dev/null | grep -q "^bad template: 0 active rows"'

# --- Storage promises (plan 267) ---------------------------------------------
# Git-ignored files can still be copied by Google Drive or another sync
# service, so no document may promise they stay on the machine. Reads only the
# four tracked documents and copies under $P7; no queue or index file is opened.

P7="$T/p267"; mkdir -p "$P7"
FORBID='machine only|stays on this machine'

# forbidden_hits <file> [extra phrase]: "line N: phrase" for every forbidden
# promise, case-insensitive.
forbidden_hits() {
  awk -v f="$FORBID${2:+|$2}" 'BEGIN { n = split(tolower(f), p, "|") }
    { l = tolower($0); for (i = 1; i <= n; i++) if (index(l, p[i])) print "line " FNR ": " p[i] }' "$1"
}
# storage_words <label> <text>: one line per required word <text> lacks.
storage_words() {
  case $2 in *git-ignored*) ;; *) echo "$1 lacks: git-ignored" ;; esac
  case $2 in *"Google Drive"*) ;; *) echo "$1 lacks: Google Drive" ;; esac
  printf '%s\n' "$2" | grep -qi sync || echo "$1 lacks: sync"
}
# queue_tpl <doc>: the IMPORT.local.md template body, indent removed; fails
# unless the anchor occurs once and a closed fence follows it.
queue_tpl() {
  awk 'index($0, "these four lines, exactly") { a++; s = 1; next }
    s == 1 && /^[ \t]*```/ { s = 2; next }
    s == 2 && /^[ \t]*```/ { s = 3; done = 1; next }
    s == 2 { sub(/^  /, ""); print }
    END { exit (a == 1 && done) ? 0 : 1 }' "$1"
}
# idx_title <doc>: the INDEX.local.md title named in Step 0; fails unless one.
idx_title() {
  awk -v a='`INDEX.local.md`: the title line `' 'i = index($0, a) { r = substr($0, i + length(a)); print substr(r, 1, index(r, "`") - 1); n++ }
    END { exit n == 1 ? 0 : 1 }' "$1"
}
# para <doc> <heading or ""> <needle> [needle]: the one paragraph (split at
# blank lines and list items, joined into one line) holding every needle, inside
# the section under <heading> or anywhere when it is empty; fails unless one.
para() {
  awk -v h="$2" -v a="$3" -v b="${4:-}" '
    function flush() { if (p != "" && index(p, a) && (b == "" || index(p, b))) { out = p; n++ } p = "" }
    h == "" { on = 1 }
    h != "" && index($0, h) == 1 { on = 1; next }
    h != "" && on && /^## / { flush(); on = 0 }
    !on { next }
    /^[ \t]*$/ || /^[0-9]+\. / || /^- / { flush() }
    !/^[ \t]*$/ { p = (p == "" ? $0 : p " " $0) }
    END { flush(); if (n == 1) print out; exit n == 1 ? 0 : 1 }' "$1"
}

# storage_problems <cmd|readme|sop> <doc>: one line per broken promise; silent if clean.
storage_problems() {
  sk=$1 sd=$2
  case $sk in
    cmd)
      forbidden_hits "$sd" | sed 's/^/forbidden at /'
      tpl=$(queue_tpl "$sd") || echo "queue template not found"
      t1=$(printf '%s\n' "$tpl" | sed -n 1p)
      case $t1 in *"(git-ignored)") ;; *) echo "queue template title does not end (git-ignored)" ;; esac
      storage_words "queue template line 4" "$(printf '%s\n' "$tpl" | sed -n 4p)"
      it=$(idx_title "$sd") || echo "INDEX.local.md title line not found"
      case $it in *"(git-ignored)") ;; *) echo "INDEX.local.md title does not end (git-ignored)" ;; esac
      rep=$(para "$sd" "" "On a teammate clone, " "Ask the maintainer to add it to the shared index") \
        || echo "teammate report not found once"
      storage_words "teammate report" "$rep" ;;
    readme)
      forbidden_hits "$sd" "that machine's own imports" | sed 's/^/forbidden at /'
      st=$(para "$sd" "## Gitignore" "INDEX.local.md") || echo "storage paragraph not found once"
      storage_words "storage paragraph" "$st"
      ad=$(para "$sd" "## Adding repos" "INDEX.local.md") || echo "adding-repos paragraph not found once"
      storage_words "adding-repos paragraph" "$ad" ;;
    sop)
      forbidden_hits "$sd" | sed 's/^/forbidden at /'
      st=$(para "$sd" "## Adding a new repo to the index" "INDEX.local.md") || echo "adding-a-repo step not found once"
      storage_words "adding-a-repo step" "$st" ;;
  esac
}
report267() {  # report267 <label> <problems>
  if [ -z "$2" ]; then ok "$1: storage wording holds"; else
    while IFS= read -r p; do bad "$1: storage wording" "$p"; done <<EOF
$2
EOF
  fi
}

report267 "import-ref" "$(storage_problems cmd "$CMD_DIR/import-ref.md")"
report267 "import-repos" "$(storage_problems cmd "$CMD_DIR/import-repos.md")"
report267 "Git README" "$(storage_problems readme "$GIT_README")"
report267 "Repo Setup SOP" "$(storage_problems sop "$SETUP_SOP")"

# Kept word for word, and the template keeps its shape.
for c in import-ref import-repos; do
  cd7="$CMD_DIR/$c.md"
  check "$c: keeps 'create them when absent'" 'grep -qF "create them when absent" "$cd7"'
  check "$c: keeps 'these four lines, exactly'" 'grep -qF "these four lines, exactly" "$cd7"'
  check "$c: teammate report keeps the shared-index referral" 'para "$cd7" "" "On a teammate clone, " "Ask the maintainer to add it to the shared index" >/dev/null'
  check "$c: queue template is title, blank, two text lines" 'queue_tpl "$cd7" | awk "NR == 1 && !/^# IMPORT.local.md/ { b = 1 } NR == 2 && \$0 != \"\" { b = 1 } NR != 2 && \$0 == \"\" { b = 1 } END { exit (NR == 4 && !b) ? 0 : 1 }"'
done
check "import-ref: keeps 'machine-local and not synced'" 'grep -qF "machine-local and not synced" "$CMD_DIR/import-ref.md"'
grep -F "machine-local and not synced" "$CMD_DIR/import-ref.md" > "$P7/kb-note.txt"
check "forbidden-phrase check accepts the true 'machine-local and not synced' note" '[ -s "$P7/kb-note.txt" ] && [ -z "$(forbidden_hits "$P7/kb-note.txt")" ]'

# Mutations put an old promise back at an anchor; they never swap out new wording.
# tpl_append <src> <dst> <n> <text>: append <text> to line <n> of the queue template.
tpl_append() {
  awk -v n="$3" -v t="$4" 'index($0, "these four lines, exactly") { s = 1 }
    s == 1 && /^[ \t]*```/ { s = 2; k = 0; print; next }
    s == 2 { k++; if (/^[ \t]*```/) s = 3; else if (k == n) $0 = $0 t }
    { print }' "$1" > "$2"
}
# title_append <src> <dst> <text>: append <text> inside the INDEX.local.md title.
title_append() {
  awk -v a='`INDEX.local.md`: the title line `' -v t="$3" 'i = index($0, a) { e = i + length(a); r = substr($0, e); $0 = substr($0, 1, e + index(r, "`") - 2) t substr(r, index(r, "`")) }
    { print }' "$1" > "$2"
}
# append_at <src> <dst> <heading or ""> <needle> <text>: append <text> to the
# first line holding <needle> (under <heading> when given).
append_at() {
  awk -v h="$3" -v a="$4" -v t="$5" 'h == "" || index($0, h) == 1 { on = 1 }
    on && !d && index($0, a) { $0 = $0 t; d = 1 } { print }' "$1" > "$2"
}
# rejected267 <label> <kind> <copy> <expected problem>
rejected267() {
  RP=$(storage_problems "$2" "$3"); RE=$4
  check "$1" 'printf "%s\n" "$RP" | grep -qF -- "$RE"'
}

# mutants <label> <cmd|readme|sop> <src>: copies of <src> with an old promise back.
mutants() {
  md="$P7/$1"; mkdir -p "$md"
  case $2 in
    cmd)
      tpl_append "$3" "$md/title.md" 1 " (this machine only)"
      rejected267 "$1: old queue title promise is rejected" cmd "$md/title.md" "queue template title does not end (git-ignored)"
      rejected267 "$1: old queue title phrase is forbidden" cmd "$md/title.md" "machine only"
      tpl_append "$3" "$md/line4.md" 4 " It stays on this machine."
      rejected267 "$1: 'stays on this machine' in template line 4 is rejected" cmd "$md/line4.md" ": stays on this machine"
      title_append "$3" "$md/index.md" " (this machine only)"
      rejected267 "$1: old INDEX.local.md title is rejected" cmd "$md/index.md" "INDEX.local.md title does not end (git-ignored)"
      append_at "$3" "$md/report.md" "" "Ask the maintainer to add it to the shared index" ' Saved to `INDEX.local.md` on this machine only.'
      rejected267 "$1: old teammate report promise is rejected" cmd "$md/report.md" ": machine only" ;;
    readme)
      append_at "$3" "$md/storage.md" "## Gitignore" "INDEX.local.md" " They hold that machine's own imports."
      rejected267 "$1: old storage paragraph promise is rejected" readme "$md/storage.md" ": that machine's own imports"
      append_at "$3" "$md/adding.md" "## Adding repos" "INDEX.local.md" ' The command then writes `INDEX.local.md` on that machine only.'
      rejected267 "$1: old adding-repos promise is rejected" readme "$md/adding.md" ": machine only" ;;
    sop)
      append_at "$3" "$md/step.md" "## Adding a new repo to the index" "INDEX.local.md" ' It writes `Resources/Git/INDEX.local.md` on that machine only.'
      rejected267 "$1: old adding-a-repo promise is rejected" sop "$md/step.md" ": machine only" ;;
  esac
}

# Synthetic good copies, written here, prove each mutation is what gets rejected.
put "$P7/good-cmd.md" "# cmd" "" \
  "The local files are git-ignored. Once the preflight passes, create them when absent:" "" \
  "- \`IMPORT.local.md\`: these four lines, exactly:" "" "  \`\`\`" \
  "  # IMPORT.local.md — Import queue (git-ignored)" "" "  One URL per line." \
  "  This file is git-ignored, but Google Drive or another sync service may copy it." "  \`\`\`" \
  "- \`INDEX.local.md\`: the title line \`# Local Index (git-ignored)\`, a blank line, then the table." "" \
  "Note: the FTS5 knowledge base is machine-local and not synced across clones." "" \
  "On a teammate clone, add: \"Saved to the git-ignored \`INDEX.local.md\`; Google Drive may still sync it. Ask the maintainer to add it to the shared index if the team needs it.\""
put "$P7/good-readme.md" "# Git" "" "## Gitignore" "" \
  "\`IMPORT.local.md\` and \`INDEX.local.md\` are git-ignored; Google Drive may still sync them." "" \
  "## Adding repos" "" \
  "On a teammate clone, the command writes the git-ignored \`INDEX.local.md\`, which Google Drive may sync." "" "## Cloned Repos"
put "$P7/good-sop.md" "# SOP" "" "## Adding a new repo to the index" "" \
  "1. On a teammate clone it writes the git-ignored \`Resources/Git/INDEX.local.md\`; Google Drive may sync it." \
  "2. Clone if core-set."
check "plan 267 self-check: synthetic good command passes" '[ -z "$(storage_problems cmd "$P7/good-cmd.md")" ]'
check "plan 267 self-check: synthetic good README passes" '[ -z "$(storage_problems readme "$P7/good-readme.md")" ]'
check "plan 267 self-check: synthetic good SOP passes" '[ -z "$(storage_problems sop "$P7/good-sop.md")" ]'
mutants "good-cmd" cmd "$P7/good-cmd.md"
mutants "good-readme" readme "$P7/good-readme.md"
mutants "good-sop" sop "$P7/good-sop.md"

# The same mutations on copies of the real documents.
mutants "import-ref copy" cmd "$CMD_DIR/import-ref.md"
mutants "import-repos copy" cmd "$CMD_DIR/import-repos.md"
mutants "Git README copy" readme "$GIT_README"
mutants "Repo Setup SOP copy" sop "$SETUP_SOP"

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
