#!/usr/bin/env bash
# Regression test for the credential preflight in /import-ref and /import-repos
# (plan 245). Reads the real command documents: checks the preflight block sits
# after the read-only copy check and before anything that reads a queue, writes
# a file, moves rows, fetches or clones, and that no ephemeral-use exception is
# left. Then extracts each preflight block by its marker and runs it against
# synthetic fixture repos under $T: clean rows pass silently; userinfo,
# credential parameters, presigned queries, repo queries and fragments are
# rejected by location only. Deliberately broken copies must fail the checks.
# Never reads real queues, indexes, logs or remotes.
#
# IMPORT_CMD_DIR points at the folder holding the two command files
# (default .claude/commands, run from the repo root).

set -u

for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done
unset IMPORT_MODE IMPORT_KIND

CMD_DIR="${IMPORT_CMD_DIR:-.claude/commands}"
[ -f "$CMD_DIR/import-ref.md" ] && [ -f "$CMD_DIR/import-repos.md" ] \
  || { echo "Cannot find import-ref.md and import-repos.md in $CMD_DIR. Run this from the repo root or set IMPORT_CMD_DIR."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found"; exit 2; }
command -v awk >/dev/null 2>&1 || { echo "awk not found"; exit 2; }
CMD_DIR="$(cd "$CMD_DIR" && pwd -P)"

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
extract() {
  awk -v m="# import-preflight:$2" '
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

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s), $passes passed)"; exit 1
fi
echo "RESULT: PASS ($passes checks)"
exit 0
