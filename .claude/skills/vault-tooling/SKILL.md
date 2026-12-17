---
name: vault-tooling
description: Studio rules for building and fixing the vault's own tooling — Claude Code hooks, MCP server setup, CLI and settings configuration, shell scripts in Vault/Scripts, git hooks, the validator and its regression tests. Use for any request to write, change, fix or test one of these, even a one-line edit, such as "add a hook that blocks X", "validate.sh is failing", "write a regression test for this script", "set up this MCP server", "make this script work on Windows". Not for AI pipelines, prompt chains, AI-output evals or n8n, Make and Zapier automations. Not for product or website code. Not for finding the cause of a hard bug; use diagnosing-bugs. Not for reviewing a finished diff; use code-quality-review.
---

# Vault tooling

This tooling runs in every teammate's session, on macOS, Linux and Windows. A bad hook can block all work, or let a secret through without anyone noticing, so settle how it fails before how it works.

## Who runs the work

- **A small job** (one fix, one script tweak): the main session does it with this skill loaded.
- **A larger build:** the main session settles the brief below and any Checkpoint A, then sends one plain helper. Use the `general-purpose` agent type with no model or effort setting. The first line of the kickoff is `Read <path>/worker.md before anything else.`, with `<path>` the absolute path of this folder. Fill the rest from the [Sub-Agent Architecture SOP](../../../Resources/SOPs/Sub-Agent%20Architecture%20SOP.md) § Dispatch brief, and list by name each protected file (below) the user has said yes to.

## Settle the brief first

Don't build on a vague request. Establish these from the request and the code. The main session asks the user for what is missing; a helper stops and reports it.

1. **Outcome.** The specific, testable result, and who or what uses the output.
2. **Trigger.** Which event, tool or command starts it, and whether it applies in the main session, in sub-agents or both.
3. **Inputs.** Format, source, which fields can be missing, and how often it runs.
4. **Failure.** The known ways it can fail, what should happen in each, and whether it then lets work through or blocks it.
5. **Limits.** Operating systems, run time, and existing behaviour that must not change.
6. **Access and approval.** Credentials or tools it needs, who holds them, and each step that needs a person's yes.

Then design before you build: write down the approach and its failure path. Where there is a real choice, name the trade-off unasked ("this one is cheaper but misses X; this one is safer but runs on every tool call").

## Hard rules

- **No credentials in files, logs or command output.** That covers scripts, config, fixtures, error messages, commits and your reply. Refer to a secret by its variable name, and check that it is set without printing it. Use obviously fake values in tests, with `x` for the body of a key. If you find a real secret, stop, say where it is without quoting it, and recommend rotating it.
- **Protected files need the user's yes first.** These are `.claude/settings.json`, anything in `.claude/hooks/`, and the git hooks in `.githooks/`. The yes covers the named change only. A helper acts only on a kickoff that says the user approved that file. Without it, put the proposed diff in your reply.
- **Never go round a guard.** If a hook, permission prompt or the auto-mode check blocks you, follow the remedy in its message, or stop and report. Don't disguise a command to slip past it, use `--no-verify`, or set or allow-list `CLAUDE_TEMPLATE_MAINTAINER`. A new Bash allowlist entry in `read-guard.sh` also needs a second person's review.
- **Helpers make no live web fetches.** Name the URL and what you need from it, and hand back. The main session fetches it.
- **Helpers never dispatch helpers.** If the work needs splitting, return the split as a spec.
- **Surgical changes.** Touch only what the request needs and match the file's style. Mention nearby problems; don't fix them.
- **Test first.** For every script change, write the test before the fix and prove it fails without the fix. § Tests says how.
- **Report honestly.** Say what you ran, on which OS, and what you did not test. "Should work on Windows" is untested.

## Shell scripts

- Scripts must run on stock macOS bash 3.2, Linux and Git Bash. Avoid `mapfile`, associative arrays, `${var,,}` and GNU-only flags. `Vault/Scripts/lib/portability-bans.tsv` lists the patterns the validator rejects.
- Start a new script with `#!/usr/bin/env bash` and `set -u`. Leave out `set -e` where the script must control its own exits, and give each failure a clear message and exit code.
- Quote every path; vault paths contain spaces. Find the repo root from the script's own location, or from `CLAUDE_PROJECT_DIR` in a hook.
- Windows `jq` ends lines with CRLF, so strip the CR. Bash reads a number with a leading zero as octal, so force base 10.
- Anything that moves, overwrites or deletes checks its target first, refuses when unsure, handles symlinks, and is safe to run twice.
- Comments say why: the platform trap, or a Claude Code behaviour you observed, with its version and OS.

## Claude Code hooks

- **Choose the failure mode by event.** Guards here block with exit 2, and their stderr goes back to Claude, so make that message name the remedy. Exit 1 does not block. SessionStart and other informational hooks always exit 0.
- **Plan for a missing `jq`.** A guard needs a conservative fallback; an informational hook exits 0.
- **Print to stdout only on purpose.** SessionStart and UserPromptSubmit stdout enters the model's context. Build JSON with `jq`, never by joining raw strings.
- **Sub-agents fire hooks too.** Their input carries `agent_id`; the main session's doesn't. Decide which the hook is for.
- **Treat hook input as untrusted.** Validate a session id or path before using it in a file name.
- **Keep it fast.** A hook on every tool call delays every tool call. Narrow the matcher before tuning the script.
- **Register it** in `.claude/settings.json` by copying an existing entry's `cygpath` wrapper, so the path resolves on Windows.
- A passing test shows the script works, not that Claude Code fires it. Live firing needs a real session; report it as open until someone has checked it.

## MCP servers and CLI configuration

- `.mcp.json` is git-ignored, and a hook blocks reading it. Work in `.mcp.json.example` with `${VAR}` placeholders, add new variable names to `.env.example` with no value, and give the user the steps to fill in their own copy.
- Choose the narrowest scope that works (this project, this clone or the user's global config) and say which you chose. Every server adds context to every session: see the [Context Overhead Audit SOP](../../../Resources/SOPs/Context%20Overhead%20Audit%20SOP.md).
- Before adding a server or package, say who publishes it, what access it gets and which version you would pin. Installing it needs the user's yes.
- Don't trust a flag, config key or new feature from memory. Check `--help` or the installed version. If only online docs can settle it, name the URL.
- Connecting, signing in and calling the server's tools happen in the main session. Until then the setup is untested.

## Tests

Every change to what a script or hook does ships with a regression test in `Vault/Scripts/tests/`, named `<subject>-regression.sh`. Extend the existing file for that script before adding one.

1. Write the case first and run it against the unfixed script. It must fail, and for the reason you expect.
2. Make the change, then run the whole test file. It must pass.
3. If the fix came first, prove the case afterwards. Most test files take the script's path from an environment variable set near the top. Save an unfixed copy with `git show <base>:<script> > <scratchpad>/old.sh`, then run `<VAR>=<scratchpad>/old.sh bash <test>`.
4. Cover what must still be allowed as well as what must be blocked, each failure path, and the no-`jq` path where there is one.
5. Run `bash Vault/Scripts/validate.sh`. If it already failed before your change, say so and show both results.

How tests are written here:

- They run from the repo root and work in a `mktemp -d` folder that an `EXIT` trap removes. They never touch the real vault, home folder or remotes.
- Exit 0 is a pass, 1 is a failure, 2 means the test could not run. **The validator only warns on exit 2, so never count it as a pass.** It shows only the last line printed, so make that line say what happened.
- The validator allows 120 seconds per test file and, on macOS, runs them with `/bin/bash` 3.2. Use `/bin/bash` there yourself.
- The portability check reads tracked files only. A new script isn't covered until it is staged; say so in your reply.
- A validator check must fail when its own input is missing or empty. A check that looked at nothing is not a pass.

## Before calling it done

- Run `code-minimalism-review`, then `code-quality-review` in single-reviewer mode, on your own diff. Code follows the [code minimalism standard](../../../Resources/Build%20Standards/code-minimalism-standard.md); a deviation is named in the plan, or put to the user where there is no plan, and the user agrees it before it is built.
- Documentation is part of the build. Search for the script's name and update each doc that describes what you changed. For something new, say what it does, what triggers it, how to run it by hand, and how to recover it or turn it off. A doc outside your scope goes under Open.
- Someone must be able to tell when the tool is broken. One that fails silently isn't done.

Hand back, in this order:

1. **Result:** done, partly done or blocked.
2. **Files** written or changed, and any protected-file diff waiting for a yes.
3. **Proof:** each command run, its result and the OS, including the failing run without the fix.
4. **Not tested:** each OS, live hook firing, MCP connection or path you could not check.
5. **Choices:** assumptions, trade-offs, and departures from the brief.
6. **Open:** questions, URLs to fetch, steps for the user, and unrelated problems you left alone.

## When to stop and ask

Stop when requirements contradict each other, access or credentials are missing, the fix needs a file outside your scope, or the job turns into another owner's work. Server hardening, networking, CI/CD and formal security audits are outside this skill. So are QA sign-off, client messages, and decisions about brand, copy or what data to track. When a tool produces a page and no style is given, use [Frontend Design Defaults](../../../Resources/Build%20Standards/frontend-design-defaults.md).

The job's reviews are set by the [Advisor Checkpoints SOP](../../../Resources/SOPs/Advisor%20Checkpoints%20SOP.md) § When to run a checkpoint, and the Orchestrator names them in the brief. In this field a job is risky when it touches a guard (`.claude/settings.json`, hooks, git hooks, `Vault/Scripts/validate.sh`, the tests in `Vault/Scripts/tests/`) or a rule file, and not otherwise. A helper returns the checkpoint request; the main session sends it.
