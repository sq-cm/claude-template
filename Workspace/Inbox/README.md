# Inbox

Your inbox for thinking, drafts, reminders and notes that don't belong to a project yet. Everything in it stays on this computer: git ignores this folder, so nothing here reaches the shared repo or your teammates.

## What goes here

- To-dos, reminders and scratch thinking
- Draft ideas before they become a project brief, an SOP change or a team request
- Notes on how the team works that aren't ready to become an SOP
- Material you've captured but haven't routed anywhere yet

## Naming convention

No strict convention. Descriptive names work better than dates:
```
[Topic or Purpose].md
```

## Structure

Flat folder. Add topic subfolders only if volume warrants it.

## Notes

- `Notes.md` is seeded here from the tracked sample `Resources/Onboarding/Notes.example.md` by whichever runs first on your clone: the SessionStart onboarding hook, `install.sh` / `install.bat`, or `/onboard`. It's a starting scratchpad, and it's never overwritten once it exists
- Not a Deliverable. The Orchestrator doesn't route work here
- Anything the team needs to share goes elsewhere: durable rules in `Resources/SOPs/`, project material in `Workspace/Projects/`, persistent memory in `Vault/Memory/`
