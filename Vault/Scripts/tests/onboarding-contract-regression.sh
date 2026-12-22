#!/usr/bin/env bash
# Inspect the onboarding document without executing any of its instructions.

set -u

command -v python3 >/dev/null 2>&1 || { echo "python3 not found; onboarding contract was not checked"; exit 2; }

python3 -B - .claude/commands/onboard.md <<'PY'
from pathlib import Path
import re
import sys

LIMIT = 64 * 1024
PATHS = (
    "Inbox/Notes.md",
    "Inbox/Personal/Notes.md",
    "Inbox/Team/Notes.md",
    "Notes/Personal/Notes.md",
)
SECTION = re.compile(r"^## Step (\d+) — (.+)$", re.MULTILINE)


def require(condition, message):
    if not condition:
        raise ValueError(message)


def check(data):
    require(len(data) <= LIMIT, f"onboard.md exceeds 64 KiB ({len(data):,} bytes)")
    try:
        text = data.decode("utf-8")
    except UnicodeDecodeError as exc:
        raise ValueError("onboard.md is not UTF-8") from exc
    lines = text.splitlines()
    require(lines[:1] == ["---"], "missing first-line frontmatter fence")
    require("---" in lines[1:], "missing closing frontmatter fence")
    frontmatter_end = lines.index("---", 1)
    require(any(re.fullmatch(r"description:\s*\S.*", line) for line in lines[1:frontmatter_end]),
            "missing frontmatter description")
    text = "\n".join(lines[frontmatter_end + 1:])
    headings = list(SECTION.finditer(text))
    require([int(heading[1]) for heading in headings] == list(range(1, 11)),
            "expected exactly ten ordered Step headings")

    def step(n):
        end = headings[n].start() if n < 10 else len(text)
        return text[headings[n - 1].start():end]

    require("caveman" in step(7).lower(), "Step 7 must retain Caveman instructions")
    require("Do you have Fable access" in step(6) and "`tier2_model_choice`" in step(6),
            "Step 6 must ask the Fable access question and set tier2_model_choice")

    scratchpad = step(4).partition("Then check if `Workspace/Inbox/Notes.md` exists")[2]
    branches = re.findall(r"^- \*\*(.+?):\*\* (.+)$", scratchpad, re.MULTILINE)
    require([label for label, _ in branches] == [
        "If it already exists", "Otherwise, if any legacy scratchpad exists", "Otherwise"
    ], "Step 4 must check destination, legacy and seed in that order, once each")
    existing, legacy, seed = [body for _, body in branches]
    require("leave both files untouched" in existing and "legacy file remains" in existing,
            "Step 4 must preserve and report a legacy file alongside an existing destination")
    require(all(f"`{path}`" in legacy for path in PATHS), "Step 4 lost a legacy scratchpad path")
    notes = "bash Vault/Scripts/migrate-notes-to-inbox.sh"
    workspace = "bash Vault/Scripts/migrate-to-workspace.sh"
    require(legacy.count(notes) == legacy.count(workspace) == 1 and legacy.index(notes) < legacy.index(workspace),
            "Step 4 must put the Notes mover before the Workspace mover in the legacy branch")
    require("Do not seed" in legacy and "skips or fails" in legacy,
            "Step 4 must suppress seeding even when migration skips or fails")
    require("`Resources/Onboarding/Notes.example.md` to `Workspace/Inbox/Notes.md`" in seed
            and all("Notes.example.md" not in body for body in (existing, legacy)),
            "Step 4 must seed only when neither destination nor legacy exists")
    require(all(command not in body for body in (existing, seed) for command in (notes, workspace)),
            "Step 4 must only describe migration in the legacy branch")


try:
    data = Path(sys.argv[1]).read_bytes()
except OSError as exc:
    print(f"Cannot read onboarding command: {exc}", file=sys.stderr)
    sys.exit(2)

try:
    check(data)
    variants = (
        ("duplicated insertion", data + b"repeated line\n" * LIMIT, "exceeds 64 KiB"),
        ("missing frontmatter", data.split(b"\n", 1)[1], "first-line frontmatter"),
        ("reordered headings", data.replace(b"## Step 6 ", b"## Step 8 ", 1), "ordered Step headings"),
        ("lost Fable flag", data.replace(b"`tier2_model_choice`", b"`some_flag`"), "Fable access question"),
        ("missing legacy path", data.replace(b"`Inbox/Team/Notes.md`", b"`omitted.md`", 1), "legacy scratchpad path"),
        ("destination and legacy coexist", data.replace(b"leave both files untouched", b"merge both files", 1),
         "preserve and report a legacy file"),
    )
    for label, broken, expected in variants:
        try:
            check(broken)
        except ValueError as exc:
            require(expected in str(exc), f"{label} failed for the wrong reason: {exc}")
        else:
            raise ValueError(f"accepted deliberately broken variant: {label}")
except ValueError as exc:
    print(f"FAIL: {exc}", file=sys.stderr)
    sys.exit(1)

print(f"PASS: onboarding contract and {len(variants)} deliberately broken variants")
PY
