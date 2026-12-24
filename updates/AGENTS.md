# updates

Read the root `AGENTS.md` first.

- Aim for a lock update alone. Add a dated migration here only when adoption needs more than moving the `playbook` flake lock.
- Name the file `YYYY-MM-DD-<slug>.md` with the date it lands. State what changed and who it affects, then give exact ordered steps to apply.
- Notes apply in date order. Keep each note readable on its own, and point to an earlier note by name when it replaces specific steps.
- When a note changes generated workflow callers, name the `project` workflow commands that re-pin them with the new revision. Callers pin a commit SHA, not the flake lock.
- Test each step against a project that has the affected surface, such as a fresh template project or an existing adopter.
