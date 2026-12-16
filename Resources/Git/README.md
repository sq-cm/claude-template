# Resources/Git

Local repository clones used by the team — tools, skill libraries, reference code.

## Convention

One subfolder per repo, named after the repo:

```
Resources/Git/
  repo-name/
  another-repo/
```

**Name collision rule:** If two repos share the same name, append the owner username as a suffix:
```
awesome-claude-plugins-quemsah/
awesome-claude-plugins-composio/
```

## Gitignore

Cloned repos are excluded from version control via the root `.gitignore` wildcard:

```
Resources/Git/*/
```

Only `INDEX.md`, `README.md`, `IMPORT.md` and `ai-cinema-manifest.md` are committed. On a teammate clone, `IMPORT.local.md` and `INDEX.local.md` hold that clone's own imports and are git-ignored. Git does not commit them, but Google Drive or another folder sync service may still copy them. No per-repo entries needed.

## Adding repos

On a maintainer copy, drop GitHub URLs into `IMPORT.md` (one per line) and run `/import-repos`. The Orchestrator will clone each repo, append it to this table, and update `INDEX.md`. On a teammate clone (push URL `no_push`), stage them in `IMPORT.local.md` instead. The command then writes `INDEX.local.md` and leaves this table alone. Both local files are git-ignored, so Git does not commit them, but Google Drive or another folder sync service may still copy them.

## Cloned Repos

| Folder | Source | Description |
|---|---|---|


## Notes

- Read-only reference use only — don't develop inside these clones
- Pull updates manually when needed; no auto-sync assumed
