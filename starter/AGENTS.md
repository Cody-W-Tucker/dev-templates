# starter

Read the root `AGENTS.md` first.

- Files here are copied into projects or read by name from tools. No loader globs this directory, so root `README.md` and `AGENTS.md` stay in the playbook and do not ship.
- Keep `agents/AGENTS.md` neutral: every project receives it unchanged. Keep project-specific rules out of it. Put anything about delivering a change under `## Making changes`: `playbook-agents show` leaves that section out for No Mistakes pipeline steps, and every other section must hold for both.
- `starter/github/` workflow callers use `__SHA__`. `project <name>-workflow` replaces it with a full commit SHA, so keep the placeholder in every caller.
- `starter/docs/` seeds new manuals through `playbook-docs init`. This repository's `docs/` symlinks `source-links.sh`, `diagrams.css`, and `mermaid-init.js` from it, so edits change the playbook manual too.
- Update `starter/README.md` when a starter file is added, moved, or changes consumer.
- When shared instructions change in a way that needs downstream edits, add a dated note in `updates/`. Otherwise projects receive the change through the flake lock.
- Verify a changed file by running its consuming tool in a throwaway Git repository.
