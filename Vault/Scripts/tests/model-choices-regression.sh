#!/usr/bin/env bash
# Regression test for Vault/Scripts/model-choices.sh (plan 242): per-clone
# model and effort choices applied to persona files under skip-worktree.
# Copies the script into a throwaway git repo under $T with two fake persona
# files and runs every case there, from a cwd outside the repo.
# Set MODEL_CHOICES_SCRIPT to test another copy.
#
# Exit 0 = all checks pass, 1 = a check failed, 2 = a prerequisite is missing.

set -u

unset CLAUDE_TEMPLATE_MAINTAINER
for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p'); do unset "$v"; done

SUBJECT="${MODEL_CHOICES_SCRIPT:-Vault/Scripts/model-choices.sh}"
[ -f "$SUBJECT" ] || { echo "Cannot find $SUBJECT. Run this from the repo root."; exit 2; }
command -v git >/dev/null 2>&1 || { echo "git not found"; exit 2; }

T=$(mktemp -d "${TMPDIR:-/tmp}/model-choices-regression.XXXXXX") || exit 2
T="$(cd "$T" && pwd -P)"
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/home" "$T/elsewhere" || exit 2
export HOME="$T/home" XDG_CONFIG_HOME="$T/home/.config"
export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL="$T/home/.gitconfig"
export GIT_CEILING_DIRECTORIES="$T" GIT_EDITOR=:
cat > "$GIT_CONFIG_GLOBAL" <<'EOF'
[user]
	name = Test
	email = test@example.invalid
[core]
	hooksPath = /dev/null
	autocrlf = false
[commit]
	gpgsign = false
[init]
	defaultBranch = main
EOF

# A space in the repo path, like the real vault.
R="$T/scratch repo"
SA=".claude/agents/senior-adviser.md"
QA=".claude/agents/qa-compliance-reviewer.md"
CH="Vault/Config/model-choices.local.md"
mkdir -p "$R/.claude/agents" "$R/Vault/Scripts" || exit 2
cp "$SUBJECT" "$R/Vault/Scripts/model-choices.sh" || exit 2
cat > "$R/$SA" <<'EOF'
---
name: Senior Adviser
description: Terse reviewer
model: claude-fable-5-2
effort: high
tools:
  - Read
---

# Odin — Senior Adviser

model: this body line is not frontmatter
EOF
cat > "$R/$QA" <<'EOF'
---
name: QA Compliance Reviewer
description: Reviews deliverables
model: claude-opus-5-6
effort: xhigh
---

# Quinn — QA Compliance Reviewer
EOF
echo "# This folder" > "$R/.claude/agents/CLAUDE.md"
echo "Vault/Config/*.local.md" > "$R/.gitignore"
( cd "$R" && git init -q && git add -A && git commit -qm seed ) || { echo "could not seed scratch repo"; exit 2; }

PASS=0
FAIL=0
pass() { PASS=$((PASS + 1)); }
fail() { FAIL=$((FAIL + 1)); echo "FAIL: $1"; }
check() { if eval "$2"; then pass; else fail "$1"; fi; }

# Runs the script from outside the repo; sets RC and OUT (stdout+stderr).
run() {
    OUT=$(cd "$T/elsewhere" && bash "$R/Vault/Scripts/model-choices.sh" "$@" 2>&1)
    RC=$?
}
g() { git -C "$R" "$@"; }
flags() { g ls-files -v -- .claude/agents | sort; }
snapshot() { { flags; cat "$R/$SA" "$R/$QA"; [ -f "$R/$CH" ] && cat "$R/$CH"; } > "$T/$1"; }
fm() { awk -v k="$2" 'NR==1{next} /^---/{exit} index($0,k":")==1{print substr($0,length(k)+3); exit}' "$R/$1"; }
flagged() { g ls-files -v -- "$1" | grep -q '^S '; }
choices() { mkdir -p "$R/Vault/Config"; printf '%s\n' "$@" > "$R/$CH"; }
reset_repo() {
    g update-index --no-skip-worktree -- "$SA" "$QA" 2>/dev/null
    g checkout -q -- "$SA" "$QA"
    rm -f "$R/$CH"
}

# --- missing choices file is a no-op ---
snapshot before
run apply
snapshot after
check "missing file: exit 0" '[ "$RC" = 0 ]'
check "missing file: nothing changed" 'cmp -s "$T/before" "$T/after"'
run unapply
check "unapply with nothing applied: exit 0" '[ "$RC" = 0 ]'

# --- invalid lines change nothing, even beside a valid one ---
choices "SeniorAdviser: claude-opus-5-6 xhigh" "QAComplianceReviewer: gpt-9 high"
snapshot before
run apply
snapshot after
check "bad model: exit 2" '[ "$RC" = 2 ]'
check "bad model: names line 2" 'printf "%s" "$OUT" | grep -q "line 2: model gpt-9"'
check "bad model: valid line 1 not applied either" 'cmp -s "$T/before" "$T/after"'

choices "SeniorAdviser: claude-opus-5-6 extreme"
snapshot before; run apply; snapshot after
check "bad effort: exit 2" '[ "$RC" = 2 ]'
check "bad effort: names line and value" 'printf "%s" "$OUT" | grep -q "line 1: effort extreme"'
check "bad effort: nothing changed" 'cmp -s "$T/before" "$T/after"'

choices "# header" "" "JuniorAdviser: claude-opus-5-6 high"
snapshot before; run apply; snapshot after
check "unknown token: exit 2" '[ "$RC" = 2 ]'
check "unknown token: names line 3" 'printf "%s" "$OUT" | grep -q "line 3: unknown role token JuniorAdviser"'
check "unknown token: nothing changed" 'cmp -s "$T/before" "$T/after"'

choices "Orchestrator: claude-opus-5-6 high"
run apply
check "Orchestrator token rejected" '[ "$RC" = 2 ] && printf "%s" "$OUT" | grep -q "Orchestrator"'

choices "SeniorAdviser: claude-opus-5-6"
run apply
check "missing effort rejected" '[ "$RC" = 2 ]'

choices "SeniorAdviser: claude-opus-5-6 high" "SeniorAdviser: claude-sonnet-5-6 low"
run apply
check "duplicate token rejected" '[ "$RC" = 2 ] && printf "%s" "$OUT" | grep -q "line 2: second choice"'

# --- apply: frontmatter shows the choice, git status stays clean ---
reset_repo
choices "Choices for this clone." '```yaml' "SeniorAdviser: claude-opus-5-6 xhigh  # no Fable access" '```'
printf 'QAComplianceReviewer: claude-sonnet-5-6 medium\r\n' >> "$R/$CH"
run apply
check "apply: exit 0" '[ "$RC" = 0 ]'
check "apply: SA model" '[ "$(fm "$SA" model)" = claude-opus-5-6 ]'
check "apply: SA effort" '[ "$(fm "$SA" effort)" = xhigh ]'
check "apply: QA from CRLF line" '[ "$(fm "$QA" model)" = claude-sonnet-5-6 ] && [ "$(fm "$QA" effort)" = medium ]'
check "apply: body model: line untouched" 'grep -q "^model: this body line is not frontmatter" "$R/$SA"'
check "apply: git status clean" '[ -z "$(g status --porcelain)" ]'
check "apply: both flagged" 'flagged "$SA" && flagged "$QA"'
check "apply: CLAUDE.md not flagged" '! flagged .claude/agents/CLAUDE.md'
snapshot before
run apply
snapshot after
check "apply twice: exit 0" '[ "$RC" = 0 ]'
check "apply idempotent" 'cmp -s "$T/before" "$T/after"'

# --- status ---
run status
check "status: exit 0" '[ "$RC" = 0 ]'
check "status: SA template and local" 'printf "%s" "$OUT" | grep -qxF "SeniorAdviser: template claude-fable-5-2 high; local claude-opus-5-6 xhigh (applied)"'
check "status: QA template and local" 'printf "%s" "$OUT" | grep -qxF "QAComplianceReviewer: template claude-opus-5-6 xhigh; local claude-sonnet-5-6 medium (applied)"'
check "status: no NOTICE when only the local choice differs" '! printf "%s" "$OUT" | grep -q NOTICE'

# --- removing a choice then apply restores that file only ---
choices "SeniorAdviser: claude-opus-5-6 xhigh"
run apply
check "remove choice: exit 0" '[ "$RC" = 0 ]'
check "remove choice: QA restored" 'g show ":$QA" | cmp -s - "$R/$QA"'
check "remove choice: QA flag cleared" '! flagged "$QA"'
check "remove choice: SA still applied" 'flagged "$SA" && [ "$(fm "$SA" model)" = claude-opus-5-6 ]'

# --- unapply round trip ---
run unapply
check "unapply: exit 0" '[ "$RC" = 0 ]'
check "unapply: SA matches index" 'g show ":$SA" | cmp -s - "$R/$SA"'
check "unapply: flags cleared" '! flagged "$SA" && ! flagged "$QA"'
check "unapply: git status clean" '[ -z "$(g status --porcelain)" ]'
run unapply
check "unapply twice: exit 0" '[ "$RC" = 0 ]'

# --- unapply refuses on an extra local edit and changes nothing for any file ---
choices "SeniorAdviser: claude-opus-5-6 xhigh" "QAComplianceReviewer: claude-sonnet-5-6 low"
run apply
echo "a local note" >> "$R/$SA"
snapshot before
run unapply
snapshot after
check "unapply refused: exit 3" '[ "$RC" = 3 ]'
check "unapply refused: names the file" 'printf "%s" "$OUT" | grep -q "$SA"'
check "unapply refused: nothing changed (QA still applied too)" 'cmp -s "$T/before" "$T/after"'
run apply
check "apply with extra edit: warns, exit 0" '[ "$RC" = 0 ] && printf "%s" "$OUT" | grep -q "WARNING.*$SA"'
check "apply with extra edit: SA left as is" 'grep -q "a local note" "$R/$SA"'
reset_repo

# --- choice equal to the template sets no flag ---
choices "SeniorAdviser: claude-fable-5-2 high"
run apply
check "equal choice: exit 0" '[ "$RC" = 0 ]'
check "equal choice: no flag" '! flagged "$SA"'
check "equal choice: file is index version" 'g show ":$SA" | cmp -s - "$R/$SA"'
run status
check "equal choice: no NOTICE" '! printf "%s" "$OUT" | grep -q NOTICE'
# ...and an applied choice that is changed to equal the template is restored.
choices "SeniorAdviser: claude-opus-5-6 high"
run apply
choices "SeniorAdviser: claude-fable-5-2 high"
run apply
check "choice back to template: flag cleared, index content" '! flagged "$SA" && g show ":$SA" | cmp -s - "$R/$SA"'
reset_repo

# --- uncommitted edit to an unflagged file is not overwritten ---
awk '{ sub(/^effort: high$/, "effort: max"); print }' "$R/$SA" > "$T/sa" && cat "$T/sa" > "$R/$SA"
choices "SeniorAdviser: claude-opus-5-6 xhigh"
run apply
check "uncommitted edit: warns, exit 0" '[ "$RC" = 0 ] && printf "%s" "$OUT" | grep -q "uncommitted edits"'
check "uncommitted edit: kept, not flagged" '[ "$(fm "$SA" effort)" = max ] && ! flagged "$SA"'
reset_repo

# --- set and set default ---
run set SeniorAdviser claude-opus-5-6 xhigh
check "set: exit 0" '[ "$RC" = 0 ]'
check "set: creates file with header" '[ -f "$R/$CH" ] && head -n 1 "$R/$CH" | grep -q "^#"'
check "set: line written" 'grep -qx "SeniorAdviser: claude-opus-5-6 xhigh" "$R/$CH"'
check "set: applied" 'flagged "$SA" && [ "$(fm "$SA" model)" = claude-opus-5-6 ]'
run set SeniorAdviser claude-sonnet-5-6 low
check "set again: replaces line" '[ "$(grep -c "^SeniorAdviser:" "$R/$CH")" = 1 ] && grep -qx "SeniorAdviser: claude-sonnet-5-6 low" "$R/$CH"'
check "set again: applied" '[ "$(fm "$SA" effort)" = low ]'
snapshot before
run set SeniorAdviser claude-sonnet-5-6 huge
snapshot after
check "set bad effort: exit 2, nothing changed" '[ "$RC" = 2 ] && cmp -s "$T/before" "$T/after"'
run set NoSuchRole claude-sonnet-5-6 low
check "set unknown token: exit 2" '[ "$RC" = 2 ]'
run set SeniorAdviser default
check "set default: exit 0" '[ "$RC" = 0 ]'
check "set default: line removed" '! grep -q "^SeniorAdviser:" "$R/$CH"'
check "set default: restored" '! flagged "$SA" && g show ":$SA" | cmp -s - "$R/$SA"'
run frobnicate
check "bad usage: exit 2" '[ "$RC" = 2 ]'
reset_repo

# --- set repairs an invalid choices file ---
# A retired model: set replaces the bad line, or set default drops it.
RETIRED="QAComplianceReviewer: claude-opus-5-5 high"
choices "SeniorAdviser: claude-opus-5-6 xhigh" "$RETIRED"
run set QAComplianceReviewer claude-sonnet-5-6 high
check "retired model, set new: exit 0, no complaint" '[ "$RC" = 0 ] && [ -z "$OUT" ]'
check "retired model, set new: line replaced, other kept" '[ "$(cat "$R/$CH")" = "SeniorAdviser: claude-opus-5-6 xhigh
QAComplianceReviewer: claude-sonnet-5-6 high" ]'
check "retired model, set new: both choices applied" '[ "$(fm "$SA" model)" = claude-opus-5-6 ] && [ "$(fm "$QA" model)" = claude-sonnet-5-6 ]'
reset_repo
choices "SeniorAdviser: claude-opus-5-6 xhigh" "$RETIRED"
run set QAComplianceReviewer default
check "retired model, set default: exit 0, line dropped" '[ "$RC" = 0 ] && [ "$(cat "$R/$CH")" = "SeniorAdviser: claude-opus-5-6 xhigh" ]'
check "retired model, set default: other choice applied, QA on the template" '[ "$(fm "$SA" model)" = claude-opus-5-6 ] && ! flagged "$QA"'
reset_repo

# A token spelt another way for the same persona is replaced, not duplicated.
choices "seniorAdviser: claude-opus-5-6 high"
run set SeniorAdviser claude-sonnet-5-6 low
check "same persona, other spelling: one line left, applied" '[ "$RC" = 0 ] && [ "$(cat "$R/$CH")" = "SeniorAdviser: claude-sonnet-5-6 low" ] && [ "$(fm "$SA" effort)" = low ]'
reset_repo

# Two bad lines, repaired one at a time.
choices "SeniorAdviser: claude-opus-5-5 high" "$RETIRED"
run set SeniorAdviser claude-opus-5-6 xhigh
check "two bad lines, first set: exit 2, first choice kept in the file" '[ "$RC" = 2 ] && grep -qx "SeniorAdviser: claude-opus-5-6 xhigh" "$R/$CH" && ! grep -q "^SeniorAdviser: claude-opus-5-5" "$R/$CH"'
check "two bad lines, first set: names only the line still bad" 'printf "%s" "$OUT" | grep -q "line 1: model claude-opus-5-5" && ! printf "%s" "$OUT" | grep -q "line 2"'
check "two bad lines, first set: says saved, not that nothing changed" 'printf "%s" "$OUT" | grep -q "SeniorAdviser was saved" && ! printf "%s" "$OUT" | grep -q "nothing changed"'
check "two bad lines, first set: nothing applied yet" '! flagged "$SA" && ! flagged "$QA" && [ -z "$(g status --porcelain)" ]'
run set QAComplianceReviewer claude-sonnet-5-6 low
check "two bad lines, second set: exit 0, both applied" '[ "$RC" = 0 ] && [ "$(fm "$SA" model)" = claude-opus-5-6 ] && [ "$(fm "$QA" model)" = claude-sonnet-5-6 ]'
reset_repo
choices "SeniorAdviser: claude-opus-5-5 high" "$RETIRED"
run set SeniorAdviser default
check "two bad lines, first set default: exit 2, says removed" '[ "$RC" = 2 ] && printf "%s" "$OUT" | grep -q "SeniorAdviser was removed" && [ "$(cat "$R/$CH")" = "$RETIRED" ]'
reset_repo

# A persona the template removed: set default drops its line, set <model> does not add one.
choices "JuniorAdviser: claude-opus-5-6 high" "SeniorAdviser: claude-opus-5-6 xhigh"
snapshot before; run set JuniorAdviser claude-sonnet-5-6 low; snapshot after
check "removed persona, set model: refused, file untouched" '[ "$RC" = 2 ] && printf "%s" "$OUT" | grep -q "unknown role token JuniorAdviser" && cmp -s "$T/before" "$T/after"'
run set JuniorAdviser default
check "removed persona, set default: line dropped, other choice applied" '[ "$RC" = 0 ] && [ "$(cat "$R/$CH")" = "SeniorAdviser: claude-opus-5-6 xhigh" ] && flagged "$SA"'
snapshot before; run set JuniorAdviser default; snapshot after
check "unknown token with no line, set default: refused, file untouched" '[ "$RC" = 2 ] && cmp -s "$T/before" "$T/after"'

# Values with whitespace are not list members, even when the words are.
reset_repo
choices "SeniorAdviser: claude-opus-5-6 xhigh"
snapshot before; run set SeniorAdviser "claude-sonnet-5-6 claude-opus-5-6" high; snapshot after
check "model with a space: refused, file untouched" '[ "$RC" = 2 ] && cmp -s "$T/before" "$T/after"'
choices "SeniorAdviser: claude-opus-5-6 xhigh"
snapshot before; run set SeniorAdviser claude-opus-5-6 "low medium"; snapshot after
check "effort with a space: refused, file untouched" '[ "$RC" = 2 ] && cmp -s "$T/before" "$T/after"'
choices "SeniorAdviser: claude-opus-5-6 xhigh"
snapshot before; run set $'SeniorAdviser\nx' default; snapshot after
check "token with a newline: refused, file untouched" '[ "$RC" = 2 ] && cmp -s "$T/before" "$T/after"'
reset_repo

# --- notices: only for a kept choice whose template default changed ---
BASE=$(g rev-parse HEAD)
awk '{ sub(/^effort: xhigh$/, "effort: high"); print }' "$R/$QA" > "$T/qa" && cat "$T/qa" > "$R/$QA"
g commit -qam "QA default effort" || { echo "could not commit QA default"; exit 2; }
NEW=$(g rev-parse HEAD)
choices "SeniorAdviser: claude-opus-5-6 xhigh" "QAComplianceReviewer: claude-sonnet-5-6 medium"
run notices "$BASE" "$NEW"
check "notices: exit 0" '[ "$RC" = 0 ]'
check "notices: QA default changed, named" 'printf "%s" "$OUT" | grep -qxF "NOTICE: template default for QAComplianceReviewer changed from claude-opus-5-6 xhigh to claude-opus-5-6 high; you'"'"'re keeping claude-sonnet-5-6 medium"'
check "notices: SA default unchanged, nothing said" '! printf "%s" "$OUT" | grep -q SeniorAdviser'
run notices "$NEW" "$NEW"
check "notices: no change, no output" '[ "$RC" = 0 ] && [ -z "$OUT" ]'
choices "QAComplianceReviewer: claude-opus-5-6 high"
run notices "$BASE" "$NEW"
check "notices: choice equals the new default, nothing said" '[ "$RC" = 0 ] && [ -z "$OUT" ]'
rm -f "$R/$CH"
run notices "$BASE" "$NEW"
check "notices: no choices file, no output" '[ "$RC" = 0 ] && [ -z "$OUT" ]'
run notices "$BASE" no-such-rev
check "notices: bad revision, exit 2" '[ "$RC" = 2 ]'
run notices "$BASE"
check "notices: one revision, exit 2" '[ "$RC" = 2 ]'
reset_repo

# --- CRLF checkout (Windows autocrlf) keeps its line endings ---
g config core.autocrlf true
rm -f "$R/$SA" && g checkout -q -- "$SA"
if grep -q $'\r$' "$R/$SA"; then
    choices "SeniorAdviser: claude-opus-5-6 xhigh"
    run apply
    check "crlf: applied" '[ "$RC" = 0 ] && flagged "$SA" && grep -q $'"'"'^model: claude-opus-5-6\r$'"'"' "$R/$SA"'
    check "crlf: every line still CRLF" '[ "$(grep -vc $'"'"'\r$'"'"' "$R/$SA")" = 0 ]'
    run unapply
    check "crlf: unapply exit 0, status clean" '[ "$RC" = 0 ] && ! flagged "$SA" && [ -z "$(g status --porcelain)" ]'
else
    fail "crlf: autocrlf checkout did not produce CRLF"
fi
g config core.autocrlf false
rm -f "$R/$SA" && g checkout -q -- "$SA"
reset_repo

# --- a flagged file that still equals the index (apply interrupted after the
# flag, before the write) is handled by apply and unapply ---
g update-index --skip-worktree -- "$SA"
run unapply
check "flagged, unwritten: unapply exit 0, flag cleared, index content" '[ "$RC" = 0 ] && ! flagged "$SA" && g show ":$SA" | cmp -s - "$R/$SA"'
g update-index --skip-worktree -- "$SA"
choices "SeniorAdviser: claude-opus-5-6 xhigh"
run apply
check "flagged, unwritten: apply writes the choice" '[ "$RC" = 0 ] && flagged "$SA" && [ "$(fm "$SA" model)" = claude-opus-5-6 ]'
reset_repo

# --- apply sets the flag before it writes: when the flag cannot be set, the
# file is left as the index has it, not dirty and unflagged ---
REAL_GIT=$(command -v git)
mkdir -p "$T/shim" || exit 2
cat > "$T/shim/git" <<EOF
#!/usr/bin/env bash
case " \$* " in *" --skip-worktree "*) exit 1 ;; esac
exec "$REAL_GIT" "\$@"
EOF
chmod +x "$T/shim/git" || exit 2
choices "SeniorAdviser: claude-opus-5-6 xhigh"
PATH="$T/shim:$PATH" run apply
check "flag fails: apply exits non-zero" '[ "$RC" != 0 ]'
check "flag fails: file not written, git status clean" 'g show ":$SA" | cmp -s - "$R/$SA" && [ -z "$(g status --porcelain)" ]'
reset_repo

# --- mid-merge and mid-rebase: apply and set touch no persona file, so
# git merge --abort and git rebase --abort still work ---
NOT_APPLIED="in progress; choices not applied"
g checkout -q -b other
awk '{ sub(/^effort: high$/, "effort: low"); print }' "$R/$SA" > "$T/sa" && cat "$T/sa" > "$R/$SA"
g commit -qam other
g checkout -q main
awk '{ sub(/^effort: high$/, "effort: medium"); print }' "$R/$SA" > "$T/sa" && cat "$T/sa" > "$R/$SA"
g commit -qam main
choices "SeniorAdviser: claude-opus-5-6 xhigh" "QAComplianceReviewer: claude-sonnet-5-6 low"
g merge -q other >/dev/null 2>&1
if [ -f "$R/.git/MERGE_HEAD" ]; then
    snapshot before; run apply; snapshot after
    check "mid-merge apply: exit 0, says why" '[ "$RC" = 0 ] && printf "%s" "$OUT" | grep -q "$NOT_APPLIED"'
    check "mid-merge apply: nothing changed" 'cmp -s "$T/before" "$T/after"'
    check "mid-merge: git merge --abort succeeds" 'g merge --abort && [ ! -f "$R/.git/MERGE_HEAD" ]'
else
    fail "mid-merge: could not create a merge conflict"
fi
g checkout -q other
g rebase main >/dev/null 2>&1
if [ -d "$R/.git/rebase-merge" ] || [ -d "$R/.git/rebase-apply" ]; then
    snapshot before; run apply; snapshot after
    check "mid-rebase apply: exit 0, says why" '[ "$RC" = 0 ] && printf "%s" "$OUT" | grep -q "$NOT_APPLIED"'
    check "mid-rebase apply: nothing changed" 'cmp -s "$T/before" "$T/after"'
    run set QAComplianceReviewer claude-sonnet-5-6 medium
    check "mid-rebase set: exit 0, says why" '[ "$RC" = 0 ] && printf "%s" "$OUT" | grep -q "$NOT_APPLIED"'
    check "mid-rebase set: choice recorded, not applied" 'grep -qx "QAComplianceReviewer: claude-sonnet-5-6 medium" "$R/$CH" && ! flagged "$QA"'
    check "mid-rebase: git rebase --abort succeeds" 'g rebase --abort >/dev/null 2>&1 && [ ! -d "$R/.git/rebase-merge" ] && [ ! -d "$R/.git/rebase-apply" ]'
    run apply
    check "after the abort: apply puts the choices on" '[ "$RC" = 0 ] && flagged "$SA" && [ "$(fm "$SA" model)" = claude-opus-5-6 ] && [ "$(fm "$QA" effort)" = medium ]'
else
    fail "mid-rebase: could not create a rebase conflict"
fi
reset_repo
g checkout -q main

# --- a file left unmerged with no merge or rebase running (a conflicted
# git stash pop) is skipped with a warning ---
awk '{ sub(/^effort: medium$/, "effort: max"); print }' "$R/$SA" > "$T/sa" && cat "$T/sa" > "$R/$SA"
g stash -q
awk '{ sub(/^effort: medium$/, "effort: low"); print }' "$R/$SA" > "$T/sa" && cat "$T/sa" > "$R/$SA"
g commit -qam "main again"
g stash pop -q >/dev/null 2>&1
if [ -n "$(g ls-files -u -- "$SA")" ] && [ ! -f "$R/.git/MERGE_HEAD" ]; then
    choices "SeniorAdviser: claude-opus-5-6 xhigh" "QAComplianceReviewer: claude-sonnet-5-6 low"
    cp "$R/$SA" "$T/conflicted"
    run apply
    check "conflict: exit 0" '[ "$RC" = 0 ]'
    check "conflict: warns" 'printf "%s" "$OUT" | grep -q "WARNING.*$SA.*conflict"'
    check "conflict: file untouched" 'cmp -s "$T/conflicted" "$R/$SA"'
    check "conflict: other persona still applied" 'flagged "$QA" && [ "$(fm "$QA" model)" = claude-sonnet-5-6 ]'
else
    fail "conflict: could not create a stash pop conflict"
fi

echo "model-choices-regression: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
