# The manual becomes a map of the system

A manual page now shows the state of the system: a map of the parts for one purpose, where each part lives, and the gaps between them in red. `playbook-docs check` requires a map on every page, no longer asks for `## How it's built`, and can require that every source file belongs to a page.

## Apply it

Only projects with a playbook manual (`docs/book.toml`) need these changes:

1. Run `playbook-docs rules` and regroup the pages by purpose. Rename, merge or split pages, and update `docs/src/SUMMARY.md` and the page list in `docs/AGENTS.md`.
2. Give every page except `index.md` a Mermaid map and a parts table with a **Lives in** column. Move the links under `## How it's built` into that column and delete the section.
3. Draw each checked gap as a red `GAP:` box and explain it under `## Gaps`. Ask the person about a missing connection that may be deliberate.
4. Optionally add `docs/coverage.toml` with `covers` globs for the source files a page must own, and `except` globs for plumbing.
5. Merge the updated `document` and `review` instructions from `starter/no-mistakes-docs.yaml` into `.no-mistakes.yaml`.
