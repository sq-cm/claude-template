#!/usr/bin/env bash

set -u

EXTRACTOR="${EXTRACTOR:-.claude/skills/review-claudemd/scripts/extract.mjs}"
[ -f "$EXTRACTOR" ] || { echo "Cannot find $EXTRACTOR. Run this from the repo root."; exit 2; }
command -v node >/dev/null 2>&1 || { echo "node not found; the extractor needs it."; exit 2; }
EXTRACTOR="$(cd "$(dirname "$EXTRACTOR")" && pwd)/$(basename "$EXTRACTOR")"
unset CLAUDE_CODE_PROJECT_DIR_NAME

T=$(mktemp -d "${TMPDIR:-/tmp}/transcript-extractor-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

MARK="[REDACTED:credential]"
# Every fake credential starts with this stem; no harmless text contains it.
STEM="Zq7-"

failures=0
TXT=""

ok()  { echo "pass  $1"; }
bad() { echo "FAIL  $1: $2"; failures=$((failures + 1)); }

# Helpers for session bodies. Each session opens with over 500 harmless characters.
cat > "$T/builder.js" <<'JS'
const rows = [];
const row = (type, content, extra = {}) => rows.push({ type, cwd: process.argv[3], message: { content }, ...extra });
const user = (text) => row('user', text);
const assistant = (text) => row('assistant', [{ type: 'text', text }]);
let toolId = 0;
const tool = (name, input) => row('assistant', [{ type: 'tool_use', id: `t${++toolId}`, name, input }]);
// Answers the most recent tool call.
const answer = (content) => row('user', [{ type: 'tool_result', tool_use_id: `t${toolId}`, content }]);
process.on('exit', () => require('fs').writeFileSync(process.argv[2], rows.map((r) => JSON.stringify(r)).join('\n') + '\n'));
const STEM = 'Zq7-';
const SECRET = STEM + 'fake-sentinel';
user('Harmless evidence. ' + 'The quick brown fox jumps over the lazy dog. '.repeat(14));
JS

newcase() {
  D="$T/$1/project"; C="$T/$1/config"; O="$T/$1/out"
  S="$C/projects/$(printf '%s' "$D" | sed 's/[^a-zA-Z0-9]/-/g')"
  mkdir -p "$D" "$S"
}
# session <id> [first cwd [later cwd]]: reads the session body (JS using the helpers above) on stdin.
session() { cat "$T/builder.js" - | node - "$S/$1.jsonl" "${2-$D}" "${3-}" || bad "$1" "fixture builder failed"; }

# extract <label> <expected sessions>: an empty or partial extraction must not pass.
extract() {
  local code state
  (cd "$D" && CLAUDE_CONFIG_DIR="$C" node "$EXTRACTOR" --out "$O" --min-size 0) > "$T/stdout" 2> "$T/stderr"; code=$?
  [ "$code" -eq 0 ] || bad "$1" "extractor exited $code"
  state=$(node -e 'const m = JSON.parse(require("fs").readFileSync(process.argv[1], "utf8")); console.log(m.sessions, m.skippedSparse.length, m.droppedForkDuplicates.length)' "$T/stdout" 2>/dev/null)
  if [ "$state" = "$2 0 0" ]; then ok "$1: $2 session(s), none skipped"; else bad "$1" "sessions/sparse/dropped: '$state', want '$2 0 0'"; fi
  TXT=$(cat "$O"/session-*.txt 2>/dev/null)
  has "$1: marker present" "$MARK"
  lacks "$1: no sentinel in output files" "$STEM"
  if grep -Fq -e "$STEM" "$T/stdout" "$T/stderr"; then bad "$1" "sentinel in stdout or stderr"; else ok "$1: no sentinel in stdout or stderr"; fi
}

has()   { case "$TXT" in *"$2"*) ok "$1" ;; *) bad "$1" "output lacks '$2'" ;; esac; }
lacks() { case "$TXT" in *"$2"*) bad "$1" "output has '$2'" ;; *) ok "$1" ;; esac; }
line()  { if printf '%s\n' "$TXT" | grep -Fxq -e "$2"; then ok "$1"; else bad "$1" "no line '$2'"; fi; }

# (a) A credential crossing a cut, with only 1, 4 or 7 of its characters before it.
newcase cut
session cut <<'JS'
// Text that puts the first k characters of the secret before the cut.
const at = (cut, tag, k, label = ' password=') => `${tag}-${k} `.padEnd(cut - k - label.length, 'x') + label + SECRET;
for (const k of [1, 4, 7]) {
  tool('Bash', { command: at(200, 'bash', k) });
  tool('PowerShell', { command: at(200, 'powershell', k) });
  tool('Agent', { prompt: at(200, 'agent', k) });
  tool('Skill', { skill: 'demo', args: at(200, 'skill', k) });
  tool('AskUserQuestion', { questions: [{ question: at(200, 'question', k) }] });
  answer(at(500, 'answer', k));
  tool('AskUserQuestion', { questions: [{ question: 'Which one?' }] });
  answer([{ type: 'text', text: at(500, 'answerparts', k) }]);
  tool('Lookup', { q: at(200 - '{"q":"'.length, 'generic', k) });
  const open = '{"q":"', close = '","password":"';
  tool('Lookup', { q: `field-${k} `.padEnd(200 - k - open.length - close.length, 'x'), password: SECRET });
  tool('Bash', { command: at(200, 'shaped', k, ' use sk' + '-') + '0123456789' });
}
tool('Lookup', { password: SECRET });
JS
extract "cut" 1
for k in 1 4 7; do
  for tag in bash powershell agent skill question answer answerparts generic field shaped; do
    L=$(printf '%s\n' "$TXT" | grep -F -e "$tag-$k ")
    case "$L" in
      "") bad "cut: $tag, $k character(s)" "summary line missing" ;;
      *Z*) bad "cut: $tag, $k character(s)" "credential prefix survives" ;;
      *) ok "cut: $tag, $k character(s)" ;;
    esac
  done
done

# (b) Sensitive labels in an unfamiliar tool: whole value masked, sibling kept.
LABELS="password PASSWD secret token Authorization credential credentials apiKey x-api-key accessToken
refresh_token clientSecret private_key secretKey SecretAccessKey GITHUB_TOKEN botToken db-password
passphrase cookie proxy-authorization secrets tokens accessKey Set-Cookie"
newcase labels
{ printf 'const labels = `%s`.split(/\\s+/);\n' "$LABELS"
  echo 'for (const l of labels) tool("Lookup", { [l]: STEM, note: "keep" });'; } | session labels
extract "labels" 1
for l in $LABELS; do
  line "label: $l" "TOOL: Lookup — {\"$l\":\"$MARK\",\"note\":\"keep\"}"
done

# (c) Nested arrays, containers, non-string values and name/value pairs.
newcase nested
session nested <<'JS'
tool('Lookup', { steps: [{ 'Client-Secret': SECRET, note: 'keep' }, ['plain', { password: STEM }]] });
tool('Lookup', { credentials: { user: STEM, list: [SECRET] }, note: 'keep' });
tool('Lookup', { password: 48151623, note: 'keep' });
tool('Lookup', { env: [{ name: 'GITHUB_TOKEN', value: STEM }, { name: 'REGION', value: 'sydney' }] });
tool('Lookup', { key: 'api_key', value: { raw: STEM }, note: 'keep' });
tool('Lookup', { tags: [{ Key: 'db-password', Value: STEM }, { Key: 'Region', Value: 'sydney' }] });
tool('Lookup', { body: `{"password": "${STEM} two words", "user": "kim"}` });
JS
extract "nested" 1
line "nested: arrays" "TOOL: Lookup — {\"steps\":[{\"Client-Secret\":\"$MARK\",\"note\":\"keep\"},[\"plain\",{\"password\":\"$MARK\"}]]}"
line "nested: container" "TOOL: Lookup — {\"credentials\":\"$MARK\",\"note\":\"keep\"}"
line "nested: number" "TOOL: Lookup — {\"password\":\"$MARK\",\"note\":\"keep\"}"
line "name/value pair" "TOOL: Lookup — {\"env\":[{\"name\":\"GITHUB_TOKEN\",\"value\":\"$MARK\"},{\"name\":\"REGION\",\"value\":\"sydney\"}]}"
line "key/value pair" "TOOL: Lookup — {\"key\":\"api_key\",\"value\":\"$MARK\",\"note\":\"keep\"}"
line "Key/Value pairs: one masked, one harmless" "TOOL: Lookup — {\"tags\":[{\"Key\":\"db-password\",\"Value\":\"$MARK\"},{\"Key\":\"Region\",\"Value\":\"sydney\"}]}"
line "nested: JSON in a string leaf" "TOOL: Lookup — {\"body\":\"{\\\"password\\\": \\\"$MARK\\\", \\\"user\\\": \\\"kim\\\"}\"}"

# (d) Quoted pairs in message text.
newcase text
session text <<'JS'
user(`Config A {"password": "${STEM} two words", "user": "kim"}`);
assistant(`Config B {'botToken': '${STEM}', 'user': 'kim'}`);
user(`Config C {"db.password" : "${STEM}a \\" tail words", "user": "kim"}`);
user(`Config D {"note": "{'secret': '${STEM} two words'} kept"}`);
user('Config E {"password": 4815162342, "user": "kim"}');
user(`Config F password=${SECRET} end`);
user(`Config G {"note": "{'user': 'kim'}", "password": "${STEM} two words"}`);
const pem = (edge) => '-----' + edge + ' PRIVATE KEY' + '-----';
user(`Split ${pem('BEGIN')}\n${STEM}first-half`);
assistant(`${STEM}second-half\n${pem('END')} end`);
JS
extract "text" 1
line "text: value with a space" "USER: Config A {\"password\": \"$MARK\", \"user\": \"kim\"}"
line "text: single quotes, short value" "ASSISTANT: Config B {'botToken': '$MARK', 'user': 'kim'}"
line "text: escaped quote in value" "USER: Config C {\"db.password\" : \"$MARK\", \"user\": \"kim\"}"
line "text: pair inside a harmless value" "USER: Config D {\"note\": \"{'secret': '$MARK'} kept\"}"
lacks "text: unquoted value" "4815162342"
line "text: label=value" "USER: Config F password=$MARK end"
line "text: harmless nested pair, then a sensitive pair" "USER: Config G {\"note\": \"{'user': 'kim'}\", \"password\": \"$MARK\"}"
line "text: PEM block split across two entries" "USER: Split [REDACTED:pem] end"

# (e) Branches that do not truncate (guards).
newcase whole
session whole <<'JS'
tool('Grep', { pattern: `password=${SECRET}` });
tool('Glob', { pattern: `token=${SECRET}` });
for (const name of ['Read', 'Write', 'Edit', 'NotebookEdit']) tool(name, { file_path: `/tmp/${name}/secret=${SECRET}` });
JS
extract "whole" 1
line "guard: Grep" "TOOL: Grep — password=$MARK"
line "guard: Glob" "TOOL: Glob — token=$MARK"
for n in Read Write Edit NotebookEdit; do line "guard: $n" "TOOL: $n — /tmp/$n/secret=$MARK"; done

# (f) A quoted value of several MB must not overflow the regex stack.
newcase huge
session huge <<'JS'
tool('Lookup', { body: `{"password": "${STEM}${'lorem ipsum '.repeat(1e6)}"}` });
JS
extract "huge" 1
line "huge: quoted value masked" "TOOL: Lookup — {\"body\":\"{\\\"password\\\": \\\"$MARK\\\"}\"}"

# (g) Harmless data survives. The last row only supplies the marker.
newcase benign
session benign <<'JS'
tool('Lookup', { tokenCount: 1234, max_tokens: 4096, tokenizer: 'bpe', keyboard: 'qwerty', author: 'kim' });
tool('Lookup', { pageToken: 'page-a1', nextPageToken: 'page-b2', next_token: 'page-c3', continuationToken: 'page-d4', syncToken: 'page-e5' });
tool('Lookup', { name: 'nextPageToken', value: 'page-f6' });
tool('Lookup', { list: [1, null, true, 'plain'], nested: { path: '/tmp/a' } });
tool('Lookup', { long: 'y'.repeat(300) });
tool('Bash', { command: 'git status --short\necho second line' });
tool('Agent', { subagent_type: 'Explore', prompt: 'Find the password reset page' });
tool('Skill', { skill: 'demo', args: 'weekly report' });
tool('Grep', { pattern: 'tokenCount' });
tool('Read', { file_path: '/tmp/notes.md' });
tool('AskUserQuestion', { questions: [{ question: 'Ship it?' }, { question: 'When?' }] });
answer('Ship it on Tuesday');
user('Usage {"tokenCount": "1234 5678", "nextPageToken": "page two of nine", "title": "Reset the password"}');
user(`Marker password=${SECRET}`);
JS
extract "benign" 1
line "survives: token counts and lookalikes" 'TOOL: Lookup — {"tokenCount":1234,"max_tokens":4096,"tokenizer":"bpe","keyboard":"qwerty","author":"kim"}'
line "survives: paging tokens" 'TOOL: Lookup — {"pageToken":"page-a1","nextPageToken":"page-b2","next_token":"page-c3","continuationToken":"page-d4","syncToken":"page-e5"}'
line "survives: harmless name/value pair" 'TOOL: Lookup — {"name":"nextPageToken","value":"page-f6"}'
line "survives: arrays, null, booleans" 'TOOL: Lookup — {"list":[1,null,true,"plain"],"nested":{"path":"/tmp/a"}}'
line "survives: 200-character limit" "TOOL: Lookup — {\"long\":\"$(printf '%0191d' 0 | tr 0 y)"
line "survives: Bash first line" 'TOOL: Bash — git status --short'
line "survives: Agent" 'TOOL: Agent — Explore — Find the password reset page'
line "survives: Skill" 'TOOL: Skill — demo weekly report'
line "survives: Grep" 'TOOL: Grep — tokenCount'
line "survives: Read" 'TOOL: Read — /tmp/notes.md'
line "survives: questions" 'TOOL: AskUserQuestion — Ship it? | When?'
line "survives: answer" 'USER (answer): Ship it on Tuesday'
line "survives: text pairs" 'USER: Usage {"tokenCount": "1234 5678", "nextPageToken": "page two of nine", "title": "Reset the password"}'

# Project identity (plan 252). A transcript counts only when its own first recorded
# cwd is the project. Excluded fixtures carry the stem in their id, their text and,
# where no path may be printed, their folder name.

# seed <id> <MMDD> <first cwd> [later cwd]: dated 2026; an empty cwd is left out.
seed() {
  session "$1" "$3" "${4-$3}" <<'JS'
user(`Body of ${process.argv[2]} in ${process.argv[3]}`);
rows.forEach((r, i) => { r.cwd = process.argv[i ? 4 : 3] || undefined; });
JS
  touch -t "2026${2}1200" "$S/$1.jsonl"
}
# grow <id> <MMDD>: extends the file to 201 MB without using disk space.
grow() {
  node -e 'require("fs").truncateSync(process.argv[1], 201 * 1024 * 1024)' "$S/$1.jsonl"
  touch -t "2026${2}1200" "$S/$1.jsonl"
}

# run <label> <expected exit> [extractor args]: TXT becomes stdout, stderr and the output folder.
run() {
  local label=$1 want=$2 code
  shift 2
  rm -rf "$O"
  (cd "$D" && CLAUDE_CONFIG_DIR="$C" node "$EXTRACTOR" --out "$O" "$@" --min-size 0) > "$T/stdout" 2> "$T/stderr"; code=$?
  if [ "$code" -eq "$want" ]; then ok "$label: exit $want"; else bad "$label" "extractor exited $code, want $want"; fi
  TXT=$({ cat "$T/stdout" "$T/stderr"; ls "$O"; cat "$O"/*; } 2>/dev/null)
  lacks "$label: no excluded id or text" "$STEM"
  lacks "$label: no foreign path" "$FOREIGN"
}
# field <expression over the manifest m>
field() { node -p "const m = JSON.parse(require('fs').readFileSync(process.argv[1], 'utf8')); $1" "$T/stdout" 2>/dev/null; }
# pick <label> <expected ids, newest first> <expected exclusions> [extractor args]
pick() {
  local label=$1 ids=$2 count=$3 got
  shift 3
  run "$label" 0 "$@"
  got=$(field 'm.files.map((f) => f.session).join(" ")')
  if [ "$got" = "$ids" ]; then ok "$label: kept $ids"; else bad "$label" "kept '$got', want '$ids'"; fi
  got=$(field 'm.excludedOtherProject')
  if [ "$got" = "$count" ]; then ok "$label: $count excluded"; else bad "$label" "excludedOtherProject '$got', want '$count'"; fi
}
# refuse <label> <expected exclusions> [extractor args]: nothing left that belongs to the project.
refuse() {
  local label=$1 count=$2
  shift 2
  run "$label" 1 "$@"
  line "$label: message with the count" "error: no transcript confirmed as this project's matched the filters; excluded $count whose first recorded cwd is another folder, missing or unreadable"
  if [ -s "$T/stdout" ] || [ -e "$O" ]; then bad "$label" "wrote a manifest or an output folder"; else ok "$label: nothing written"; fi
}

# (h) Two projects with one slug. The excluded files are newer than the genuine one.
newcase same.slug
FOREIGN="$T/same-slug/project"
seed own 0101 "$D"
seed "${STEM}foreign" 0201 "$FOREIGN"
seed "${STEM}nocwd" 0301 ""
pick "same slug, --count 1" "own" 2 --count 1
pick "same slug" "own" 2

# (i) Only the first recorded cwd decides, and it must be absolute.
newcase first.cwd
FOREIGN="$T/first-cwd/project"
seed own 0101 "$D"
seed own-moved 0102 "$D" "$D/sub"
seed own-left 0103 "$D" "$T/elsewhere"
seed own-slash 0104 "$D/"
pick "first cwd is the project" "own-slash own-left own-moved own" 0
seed "${STEM}foreign-first" 0201 "$FOREIGN" "$D"
seed "${STEM}sub-first" 0202 "$D/sub" "$D"
seed "${STEM}relative" 0203 "."
session "${STEM}number" <<'JS'
rows[0].cwd = 42;
user(`Body of ${process.argv[2]}`);
JS
pick "first cwd is not the project" "own-slash own-left own-moved own" 4

# (j) Nothing in the folder belongs to the project.
newcase all.foreign
FOREIGN="$T/all-foreign/project"
seed "${STEM}foreign" 0201 "$FOREIGN"
seed "${STEM}nocwd" 0202 ""
seed "${STEM}relative" 0203 "."
refuse "all invalid" 3

# (k) CLAUDE_CODE_PROJECT_DIR_NAME. The slug folder holds a genuine file that must not be used.
newcase named.dir
FOREIGN="$T/named-dir/project"
seed own-slug 0401 "$D"
S="$C/projects/shared"; mkdir "$S"
seed "${STEM}foreign" 0201 "$FOREIGN"
seed "${STEM}nocwd" 0301 ""
export CLAUDE_CODE_PROJECT_DIR_NAME=shared
refuse "named folder, all foreign" 2
seed own-named 0101 "$D"
pick "named folder, --count 1" "own-named" 2 --count 1
unset CLAUDE_CODE_PROJECT_DIR_NAME

# (l) Long names. Foreign entries sit on both sides of the genuine one, so either
# directory order meets a foreign file, and a foreign folder, first.
LONG=$(printf '%0100d' 0 | tr 0 y)
newcase "long.$LONG"
FOREIGN="$T/long-$LONG/project"
EXACT="$S"; rmdir "$EXACT"
PREFIX="$C/projects/$(basename "$EXACT" | cut -c1-100)"
for n in 1 9; do S="$PREFIX-$n-$STEM"; mkdir "$S"; seed "${STEM}only" 0201 "$FOREIGN"; done
run "long name, foreign folders only" 1
line "long name, foreign folders only: not found" "error: transcript directory not found: $EXACT"
S="$PREFIX-5-own"; mkdir "$S"
seed "a-$STEM" 0202 "$FOREIGN"
seed m-own 0101 "$D"
seed "z-$STEM" 0203 "$FOREIGN"
pick "long name, --count 1" "m-own" 2 --count 1
S="$EXACT"; mkdir "$S"
seed "${STEM}exact" 0204 "$FOREIGN"
refuse "long name, exact folder all foreign" 1

# (m) The other filters still work, and run before the exclusion count.
newcase other.filters
FOREIGN="$T/other-filters/project"
seed own-old 0101 "$D"
seed "${STEM}old" 0102 "$FOREIGN"
seed own-mid 0301 "$D"
seed own-new 0302 "$D"
seed "${STEM}new" 0303 "$FOREIGN"
pick "--exclude own" "own-mid own-old" 2 --exclude own-new
pick "--exclude foreign" "own-new own-mid own-old" 1 --exclude "${STEM}new"
pick "--since" "own-new own-mid" 1 --since 2026-02-01
printf '%30000s\n' '' >> "$S/own-mid.jsonl"
pick "--min-size" "own-mid" 0 --min-size 20480
run "filters match nothing" 1 --min-size 99999
line "filters match nothing: message" "error: no sessions matched the filters"

# (n) The 200 MB limit. A foreign file is dropped before its path can be printed.
newcase big.files
FOREIGN="$T/big-files/project"
seed own 0101 "$D"
seed "${STEM}big" 0201 "$FOREIGN"; grow "${STEM}big" 0201
pick "oversized foreign file" "own" 1 --count 1
seed own-big 0202 "$D"; grow own-big 0202
pick "oversized own file" "own" 1 --count 1
line "oversized own file: message" "skipping $S/own-big.jsonl: 201.0 MB exceeds the 200 MB limit"

# (o) Entries that cannot be read are skipped, not fatal.
newcase un.readable
FOREIGN="$T/un-readable/project"
seed own 0101 "$D"
ln -s "$T/missing" "$S/${STEM}dangling.jsonl"
ln -s "${STEM}loop.jsonl" "$S/${STEM}loop.jsonl"
mkdir "$S/${STEM}folder.jsonl"
pick "unreadable entries" "own" 1

# (p) A multi-byte character split across two 64 KB reads.
newcase multi.byte
FOREIGN="$T/multi-byte/project"
D="$T/multi.byte/café"; S="$C/projects/shared"; mkdir "$D" "$S"
session own <<'JS'
rows.unshift({ pad: '' });
const before = JSON.stringify(rows[0]).length + 1 + Buffer.from(JSON.stringify(rows[1])).indexOf('é');
rows[0].pad = 'x'.repeat(64 * 1024 - 1 - before);
JS
export CLAUDE_CODE_PROJECT_DIR_NAME=shared
pick "split character in cwd" "own" 0 --project-dir "$D"
unset CLAUDE_CODE_PROJECT_DIR_NAME

# Compaction summaries (plan 253). Only the isCompactSummary flag marks one, never its wording.

# (q) A flagged summary in each shape a user record can take, among genuine records.
newcase compact
session compact <<'JS'
const flagged = { isCompactSummary: true };
row('user', 'Generated recap as a string', flagged);
row('user', '<command-name>/demo</command-name><command-args>Generated recap as a command</command-args>', flagged);
row('user', [{ type: 'text', text: 'Generated recap as a text array' }], flagged);
tool('AskUserQuestion', { questions: [{ question: 'Which day?' }] });
row('user', [{ type: 'tool_result', tool_use_id: `t${toolId}`, content: 'Generated recap as an answer' }], flagged);
answer('Genuine answer, Tuesday');
user('This session is being continued from a previous conversation. Genuine unflagged record');
row('user', 'Genuine record flagged false', { isCompactSummary: false });
row('user', '<command-name>/demo</command-name><command-args>genuine command</command-args>');
assistant('Genuine assistant text');
row('user', 'Synthetic meta record', { isMeta: true });
row('user', 'Synthetic sidechain prompt', { isSidechain: true });
row('assistant', [{ type: 'text', text: 'Synthetic sidechain reply' }], { isSidechain: true });
user(`Marker password=${SECRET}`);
JS
extract "compact" 1
line "compact, survives: unflagged record" "USER: This session is being continued from a previous conversation. Genuine unflagged record"
line "compact, survives: isCompactSummary false" "USER: Genuine record flagged false"
line "compact, survives: command" "USER (command): /demo genuine command"
line "compact, survives: answer" "USER (answer): Genuine answer, Tuesday"
line "compact, survives: assistant text" "ASSISTANT: Genuine assistant text"
TXT="$TXT $(cat "$T/stdout" "$T/stderr")"
for shape in "a string" "a command" "a text array" "an answer"; do
  lacks "compact, excluded: summary as $shape" "Generated recap as $shape"
done
lacks "compact, excluded: meta and sidechain records" "Synthetic"

# (r) A session holding only a long summary has no evidence left, so it is sparse.
newcase compact.only
session only-summary <<'JS'
rows.length = 0;
row('user', 'Generated recap. ' + 'The quick brown fox jumps over the lazy dog. '.repeat(14), { isCompactSummary: true });
JS
run "compact only" 0
GOT=$(field '[m.sessions, m.skippedSparse.length, m.droppedForkDuplicates.length, ...m.skippedSparse].join(" ")')
if [ "$GOT" = "0 1 0 only-summary" ]; then ok "compact only: reported as sparse"; else bad "compact only: reported as sparse" "sessions/sparse/dropped/ids: '$GOT', want '0 1 0 only-summary'"; fi

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
