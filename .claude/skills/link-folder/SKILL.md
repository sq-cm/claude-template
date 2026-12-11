---
name: link-folder
description: Link a folder from outside the vault (for example a Google Drive shared folder) into Workspace/, list the links, or remove one. Handles /link-folder add, /link-folder list and /link-folder remove. Runs Vault/Scripts/link-folder.sh. Use when the user invokes /link-folder or /onboard hands off to it. Explicit invocation tool; do not fire automatically.
disable-model-invocation: true
argument-hint: "add | list | remove <name>"
---

Links live in `Workspace/`, next to `Workspace/Projects/`. All the safety checks are in the script; don't repeat or work around them. Run every command from the repo root and show the person the script's message as it is.

## add

1. Ask the person to type or paste the full path of the folder they want to link. Never search for it, guess it or auto-detect Google Drive. You can give an example, written exactly like this, with the placeholder left in:
   - macOS Google Drive: `~/Library/CloudStorage/GoogleDrive-<your-email>/Shared drives/<drive name>/Shared Projects`

   Never write their real email address into a file, a note or memory.
2. Ask what name the link should have in `Workspace/` (for example `Shared Projects`). `Projects`, `Chats` and `Inbox` are taken by the vault's own folders, in any letter case, and the script refuses them.
3. Run `bash Vault/Scripts/link-folder.sh add "<path>" "<name>"`. If it refuses, explain the message in plain words and ask again.
4. On Windows, a network path (`\\server\share`) gets a printed `mklink /D` command instead. Tell the person it needs admin rights or Developer Mode, and that they run it themselves.

## list

Run `bash Vault/Scripts/link-folder.sh list`. It shows each link and its folder, and marks broken ones.

## remove

Run `bash Vault/Scripts/link-folder.sh remove "<name>"`. It deletes only the link, never a real folder and never the linked folder's contents.

## Tell the person (once, after the first add)

- Links are per-clone: git ignores them, so they stay on this computer only.
- Edits made through a link change the real folder, for everyone who shares it.
- Searches (`rg`) don't look inside links.
- If your editor misbehaves, run `/link-folder remove`.
