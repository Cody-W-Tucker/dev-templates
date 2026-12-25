# starter

This directory holds files that playbook tools copy, print, or compare in downstream projects. Nothing here is packaged as a tool itself.

| Path | Consumer | Purpose |
| --- | --- | --- |
| `agents/AGENTS.md` | `playbook-agents show`, `playbook-doctor` | Shared agent instructions for every adopting project. |
| `agents/pointer.md` | `playbook-agents init` and `adopt` | Pointer appended to a project's `AGENTS.md`. |
| `agents/rules.md` | `playbook-agents rules` | Rules for writing `AGENTS.md` and other agent instruction files. |
| `docs/` | `playbook-docs init` | Seed for a project's `docs/` manual: instructions, book support files, and first pages. |
| `docs-writing.md` | `playbook-docs rules` | Shared writing standard for manual pages. |
| `no-mistakes-docs.yaml` | Printed by `playbook-docs init` | Document and review instructions for a project's `.no-mistakes.yaml`. |
| `github/` | `project pr-workflow`, `audit-workflow`, `update-workflow`, `docs-workflow` | Workflow caller templates with a `__SHA__` placeholder. |

Each file is read by name from a tool or workflow. This repository's `docs/` directory symlinks the shared diagram and source-link files from `starter/docs/`.

Read [Start a project from a template](../docs/src/start-template.md) and [Opt into a manual](../docs/src/add-manual.md) for the experience.
