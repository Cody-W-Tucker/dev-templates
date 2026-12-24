# Human experience manual and deterministic docs lint

`playbook-docs check` now enforces the human-experience manual standard in `lint`, right after the No Mistakes `document` step runs. The manual is strictly for the person using the project, with a compact `## How it's built` section linking 1 to 6 top-level source files so an agent pointed at a page can inspect or recreate the system.

## Apply it

Only projects with a playbook manual (`docs/book.toml`) need these changes:

1. Rename `## Changing it` to `## How it's built` on every feature page and trim each section to 1 to 6 unique top-level repository links.
2. Move all procedures, operator commands (`systemctl`, `journalctl`, `sops edit`, `git revert`, `curl http`), numbered step lists, and non-`mermaid` fenced code blocks — including disaster recovery — out of `docs/src/` into skills.
3. Shorten prose sentences over 35 words, bullets or table cells over 65 words, and `README.md` over 40 lines; ensure every `.md` file in `docs/src/` is listed in `docs/src/SUMMARY.md`.
4. Remove any exemption in `docs/AGENTS.md` that overrides the shared standard or asks for CLI/schema/contributor reference pages.
5. Merge the updated `document.instructions` from `starter/no-mistakes-docs.yaml` into `.no-mistakes.yaml`.
6. Update `docs/src/index.md` to open with the project's purpose, a conceptual loop diagram, and a short `How it works` table.
