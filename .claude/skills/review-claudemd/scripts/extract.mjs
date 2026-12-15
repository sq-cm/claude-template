#!/usr/bin/env node

import fs from 'node:fs';
import path from 'node:path';
import os from 'node:os';
import { StringDecoder } from 'node:string_decoder';

const args = process.argv.slice(2);
function argVal(name, fallback) {
  const i = args.indexOf(name);
  return i !== -1 && args[i + 1] !== undefined ? args[i + 1] : fallback;
}
const OUT = argVal('--out');
const COUNT = parseInt(argVal('--count', '20'), 10);
const MIN_SIZE = parseInt(argVal('--min-size', '20480'), 10);
// Transcripts are read whole into memory; skip any larger than this.
const MAX_SIZE = 200 * 1024 * 1024;
const SINCE = argVal('--since', null);
const EXCLUDED_SESSION_ID = argVal('--exclude', null);
const PROJECT_DIR = path.resolve(argVal('--project-dir', process.cwd()));

if (!OUT) {
  console.error('error: --out <dir> is required');
  process.exit(1);
}
if (Number.isNaN(COUNT) || COUNT < 1) {
  console.error('error: --count must be a positive integer');
  process.exit(1);
}
if (Number.isNaN(MIN_SIZE) || MIN_SIZE < 0) {
  console.error('error: --min-size must be a non-negative integer (bytes)');
  process.exit(1);
}

// Claude Code stores transcripts under ~/.claude/projects/<slug>/ where <slug>
// is the project path with every non-alphanumeric character replaced by '-'.
// A non-empty CLAUDE_CONFIG_DIR replaces ~/.claude. A non-empty
// CLAUDE_CODE_PROJECT_DIR_NAME names the folder under projects/ in place of the
// slug, honoured only alongside CLAUDE_CONFIG_DIR (env-vars.md); when
// that folder is missing, the slug lookup below runs as usual.
// Names over 200 characters are truncated with a hash of the full path appended
// (sessions.md). The hash rule is undocumented, so when the exact name is missing
// this lookup scans for folders sharing the slug's first 100 characters (half the
// documented cutoff, so the match does not hinge on its exact value) and keeps the
// first one holding a transcript of this project (isOwnTranscript).
const slug = PROJECT_DIR.replace(/[^a-zA-Z0-9]/g, '-');
const configDir = process.env.CLAUDE_CONFIG_DIR || path.join(os.homedir(), '.claude');
const projectsDir = path.join(configDir, 'projects');
const namedDir =
  process.env.CLAUDE_CONFIG_DIR && process.env.CLAUDE_CODE_PROJECT_DIR_NAME
    ? path.join(projectsDir, process.env.CLAUDE_CODE_PROJECT_DIR_NAME)
    : null;
const PREFIX_LEN = 100;
// First "cwd" recorded in a transcript, read line by line in chunks so a large
// file is not loaded whole; undefined when no line has one.
function fileCwd(file) {
  const fd = fs.openSync(file, 'r');
  try {
    const buf = Buffer.alloc(64 * 1024);
    const decoder = new StringDecoder('utf8');
    let rest = '';
    let n;
    while ((n = fs.readSync(fd, buf, 0, buf.length, null)) > 0) {
      // Only the new chunk is split, so a very long line is not rescanned per chunk.
      const lines = decoder.write(buf.subarray(0, n)).split('\n');
      lines[0] = rest + lines[0];
      rest = lines.pop();
      for (const line of lines) {
        if (!line.includes('"cwd"')) continue;
        try {
          const cwd = JSON.parse(line).cwd;
          if (cwd !== undefined) return cwd;
        } catch {}
      }
    }
    try {
      return JSON.parse(rest).cwd;
    } catch {}
    return undefined;
  } finally {
    fs.closeSync(fd);
  }
}
// Different paths can share a slug, so the folder does not prove whose transcript it
// is. The first recorded cwd does; later ones change when the session moves.
function isOwnTranscript(file) {
  try {
    const cwd = fileCwd(file);
    return path.isAbsolute(cwd) && path.resolve(cwd) === PROJECT_DIR;
  } catch {
    return false; // unreadable, or the cwd is missing or not a string
  }
}
let convoDir = namedDir && fs.existsSync(namedDir) ? namedDir : path.join(projectsDir, slug);
if (!fs.existsSync(convoDir) && slug.length > PREFIX_LEN && fs.existsSync(projectsDir)) {
  const match = fs
    .readdirSync(projectsDir)
    .filter((name) => name !== slug && name.startsWith(slug.slice(0, PREFIX_LEN)))
    .map((name) => path.join(projectsDir, name))
    .find((dir) => {
      // An unreadable or vanished candidate is skipped, not fatal.
      try {
        return fs.readdirSync(dir).some((f) => f.endsWith('.jsonl') && isOwnTranscript(path.join(dir, f)));
      } catch {
        return false;
      }
    });
  if (match) convoDir = match;
}
if (!fs.existsSync(convoDir)) {
  console.error(`error: transcript directory not found: ${convoDir}`);
  console.error('hint: run from the project root, or pass --project-dir <path>');
  process.exit(1);
}

const sinceMs = SINCE ? Date.parse(SINCE) : null;
if (SINCE && Number.isNaN(sinceMs)) {
  console.error(`error: --since must be YYYY-MM-DD, got: ${SINCE}`);
  process.exit(1);
}
let excludedOtherProject = 0;
const sessions = fs
  .readdirSync(convoDir)
  .filter((f) => f.endsWith('.jsonl'))
  .flatMap((f) => {
    let st;
    try {
      st = fs.statSync(path.join(convoDir, f));
    } catch {
      return []; // vanished, or a broken link
    }
    return { id: f.replace(/\.jsonl$/, ''), file: path.join(convoDir, f), size: st.size, mtimeMs: st.mtimeMs };
  })
  .filter((s) => s.id !== EXCLUDED_SESSION_ID)
  .filter((s) => s.size >= MIN_SIZE)
  .filter((s) => (sinceMs ? s.mtimeMs >= sinceMs : true))
  // Before the size limit, whose message prints the file path.
  .filter((s) => {
    if (isOwnTranscript(s.file)) return true;
    excludedOtherProject++;
    return false;
  })
  .filter((s) => {
    if (s.size <= MAX_SIZE) return true;
    console.error(`skipping ${s.file}: ${(s.size / 1024 / 1024).toFixed(1)} MB exceeds the ${MAX_SIZE / 1024 / 1024} MB limit`);
    return false;
  })
  .sort((a, b) => b.mtimeMs - a.mtimeMs)
  .slice(0, COUNT);

if (sessions.length === 0) {
  console.error(
    excludedOtherProject > 0
      ? `error: no transcript confirmed as this project's matched the filters; excluded ${excludedOtherProject} whose first recorded cwd is another folder, missing or unreadable`
      : 'error: no sessions matched the filters'
  );
  process.exit(1);
}

const CREDENTIAL = '[REDACTED:credential]';
// Labels are compared lower-cased, with separators dropped.
const SENSITIVE_LABEL =
  /^(credentials?|tokens)$|(password|passwd|passphrase|secrets?|apikey|accesskey|token|privatekey|secretkey|cookie|authorization)$/;
const PAGING_LABEL = /^(pagetoken|nextpagetoken|nexttoken|continuationtoken|synctoken)$/;
function isSensitiveLabel(label) {
  const name = label.toLowerCase().replace(/[-_]/g, '');
  return SENSITIVE_LABEL.test(name) && !PAGING_LABEL.test(name);
}

// "label": "value" in text. A harmless value is searched for pairs of its own.
// The value match is lazy: a greedy one overflows the regex stack on multi-MB values.
const QUOTED_PAIR = /(["'])([\w.-]+)\1(\s*:\s*)(["'])((?:\\.|[^\\])*?)\4/g;
function maskQuotedPair(_, q, label, sep, vq, value) {
  const masked = isSensitiveLabel(label) ? CREDENTIAL : value.replace(QUOTED_PAIR, maskQuotedPair);
  return q + label + q + sep + vq + masked + vq;
}

const REDACTIONS = [
  [/-----BEGIN [A-Z ]+-----[\s\S]*?-----END [A-Z ]+-----/g, '[REDACTED:pem]'],
  [/\bsk-[A-Za-z0-9_-]{10,}\b/g, '[REDACTED:api-key]'],
  [/\bgh[pousr]_[A-Za-z0-9]{20,}\b/g, '[REDACTED:github-token]'],
  [/\bxox[baprs]-[A-Za-z0-9-]{10,}\b/g, '[REDACTED:slack-token]'],
  [/\bAKIA[A-Z0-9]{16}\b/g, '[REDACTED:aws-key]'],
  [/\beyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9._-]{10,}\b/g, '[REDACTED:jwt]'],
  [/\b(bearer)\s+[A-Za-z0-9._~+/=-]{15,}/gi, '$1 [REDACTED:token]'],
  [QUOTED_PAIR, maskQuotedPair],
  // The lookahead leaves an already masked quoted value alone.
  [/\b((?:api[_-]?key|access[_-]?token|auth[_-]?token|secret|password|passwd|token)["']?\s*[=:]\s*)["']?(?!\[REDACTED:credential\]["'])[^\s"']{8,}/gi, `$1${CREDENTIAL}`],
  [/\b[A-Fa-f0-9]{48,}\b/g, '[REDACTED:hex]'],
  [/\b(?=[A-Za-z0-9/]*[+=])[A-Za-z0-9+/]{64,}={0,2}(?![A-Za-z0-9+/=])/g, '[REDACTED:base64]'],
];
function redact(text) {
  let out = text;
  for (const [re, sub] of REDACTIONS) out = out.replace(re, sub);
  return out;
}
// Masked copy of a tool input. A credential cut short no longer matches
// REDACTIONS, so this runs before anything is serialised or truncated.
function redactInput(value) {
  if (typeof value === 'string') return redact(value);
  if (Array.isArray(value)) return value.map(redactInput);
  if (value === null || typeof value !== 'object') return value;
  const namesSecret = Object.entries(value).some(
    ([k, v]) => /^(name|key)$/i.test(k) && typeof v === 'string' && isSensitiveLabel(v)
  );
  return Object.fromEntries(
    Object.entries(value).map(([k, v]) => [
      k,
      isSensitiveLabel(k) || (namesSecret && /^value$/i.test(k)) ? CREDENTIAL : redactInput(v),
    ])
  );
}

function stripNoise(text) {
  return text
    .replace(/<system-reminder>[\s\S]*?<\/system-reminder>/g, '')
    .replace(/<local-command-stdout>[\s\S]*?<\/local-command-stdout>/g, '')
    .replace(/<local-command-caveat>[\s\S]*?<\/local-command-caveat>/g, '')
    .trim();
}

const TRUNC = 200;
function firstLine(s) {
  return String(s ?? '').split('\n')[0].slice(0, TRUNC);
}
function toolDigest(name, rawInput = {}) {
  const input = redactInput(rawInput);
  switch (name) {
    case 'Bash':
    case 'PowerShell':
      return firstLine(input.command);
    case 'Read':
    case 'Write':
    case 'Edit':
    case 'NotebookEdit':
      return input.file_path ?? '';
    case 'Glob':
    case 'Grep':
      return input.pattern ?? '';
    case 'Agent':
      return `${input.subagent_type ?? 'general-purpose'} — ${firstLine(input.prompt)}`;
    case 'Skill':
      return `${input.skill ?? ''} ${firstLine(input.args ?? '')}`.trim();
    case 'AskUserQuestion': {
      const qs = Array.isArray(input.questions) ? input.questions.map((q) => q.question) : [];
      return firstLine(qs.join(' | '));
    }
    default: {
      try {
        return JSON.stringify(input).slice(0, TRUNC);
      } catch {
        return '';
      }
    }
  }
}

fs.mkdirSync(OUT, { recursive: true });
const manifest = [];

const extracted = [];

for (const s of sessions) {
  const lines = fs.readFileSync(s.file, 'utf8').split('\n').filter(Boolean);
  const out = [];
  const toolNameById = new Map();
  for (const raw of lines) {
    let o;
    try {
      o = JSON.parse(raw);
    } catch {
      continue;
    }
    if (o.isSidechain === true) continue; // subagent chatter, not the main conversation (not in docs; observed)
    if (o.type === 'user') {
      if (o.isMeta) continue;
      if (o.isCompactSummary === true) continue; // generated by compaction, not said by the user
      const c = o.message?.content;
      if (typeof c === 'string') {
        const cmd = c.match(/<command-name>([\s\S]*?)<\/command-name>/);
        if (cmd) {
          const cmdArgs = c.match(/<command-args>([\s\S]*?)<\/command-args>/);
          out.push(`USER (command): ${cmd[1].trim()} ${cmdArgs ? cmdArgs[1].trim() : ''}`.trim());
          continue;
        }
        const text = stripNoise(c);
        if (text) out.push(`USER: ${text}`);
      } else if (Array.isArray(c)) {
        for (const b of c) {
          if (b.type === 'text') {
            const text = stripNoise(b.text ?? '');
            if (text) out.push(`USER: ${text}`);
          } else if (b.type === 'tool_result' && toolNameById.get(b.tool_use_id) === 'AskUserQuestion') {
            const rc = b.content;
            const text = stripNoise(
              typeof rc === 'string'
                ? rc
                : Array.isArray(rc)
                  ? rc.filter((x) => x.type === 'text').map((x) => x.text).join(' ')
                  : ''
            );
            if (text) out.push(`USER (answer): ${redact(text).slice(0, 500)}`);
          }
        }
      }
    } else if (o.type === 'assistant') {
      const c = o.message?.content;
      if (!Array.isArray(c)) continue;
      for (const b of c) {
        if (b.type === 'text') {
          const text = (b.text ?? '').trim();
          if (text) out.push(`ASSISTANT: ${text}`);
        } else if (b.type === 'tool_use') {
          toolNameById.set(b.id, b.name);
          out.push(`TOOL: ${b.name} — ${toolDigest(b.name, b.input)}`);
        }
      }
    }
  }

  // Per entry: a quote left open by a cut summary must not pair with one in a later entry.
  // The PEM pattern then runs on the joined body, for a block split across two entries.
  extracted.push({ session: s, body: out.map(redact).join('\n\n').replace(REDACTIONS[0][0], REDACTIONS[0][1]) + '\n' });
}

const MIN_EXTRACTED = 500;
const sparse = extracted.filter((a) => a.body.length < MIN_EXTRACTED).map((a) => a.session.id);
const substantive = extracted.filter((a) => a.body.length >= MIN_EXTRACTED);

// /branch and --fork-session copy the history up to the fork point into a new
// .jsonl (sessions.md); a plain resume keeps writing to the same file.
const dropped = [];
const kept = substantive.filter((a, ai) => {
  const dup = substantive.some((b, bi) => {
    if (b === a) return false;
    if (b.body === a.body) return bi < ai;
    return b.body.length > a.body.length && b.body.startsWith(a.body.slice(0, -1));
  });
  if (dup) dropped.push(a.session.id);
  return !dup;
});

for (const { session: s, body } of kept) {
  const dest = path.join(OUT, `session-${s.id}.txt`);
  fs.writeFileSync(dest, body);
  manifest.push({
    file: dest,
    session: s.id,
    lastActive: new Date(s.mtimeMs).toISOString(),
    rawBytes: s.size,
    extractedBytes: Buffer.byteLength(body),
  });
}

console.log(
  JSON.stringify(
    { transcriptDir: convoDir, sessions: manifest.length, skippedSparse: sparse, droppedForkDuplicates: dropped, excludedOtherProject, files: manifest },
    null,
    2
  )
);
