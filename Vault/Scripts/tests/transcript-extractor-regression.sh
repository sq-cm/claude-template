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
const row = (type, content) => rows.push({ type, cwd: process.argv[3], message: { content } });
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
# session <id>: reads the session body (JS using the helpers above) on stdin.
session() { cat "$T/builder.js" - | node - "$S/$1.jsonl" "$D" || bad "$1" "fixture builder failed"; }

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

if [ "$failures" -gt 0 ]; then
  echo "RESULT: FAIL ($failures check(s))"; exit 1
fi
echo "RESULT: PASS"
exit 0
