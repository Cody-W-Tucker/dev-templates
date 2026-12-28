# docs

This directory is the playbook's manual. It builds with mdBook from `docs/src/` and publishes to GitHub Pages on every push to `main`.

## Layout

| Path | Holds |
| --- | --- |
| `book.toml` | mdBook settings, source links, Mermaid support, and edit links. |
| `src/` | Manual pages and `SUMMARY.md`. The No Mistakes `document` step owns this directory. |
| `AGENTS.md` | Project-specific instructions for anyone writing in `docs/src/`. |
| `source-links.sh`, `diagrams.css`, `mermaid-init.js` | Symlinks to `starter/docs/`, shared with project manuals. |

The manual maps how the playbook fits together. Each page shows one purpose: a map of its parts, where each part lives, and the gaps between them. Read the published book at <https://cody-w-tucker.github.io/dev-templates/>.

The No Mistakes `document` step updates the pages that own the changed files. Agents read the book to learn how the parts connect and leave page edits to that step unless the person asks them to edit a page.

## Commands

| Command | Purpose |
| --- | --- |
| `nix build --no-link .#checks.x86_64-linux.docs` | Build the manual and run `playbook-docs check`. |
| `nix run .#playbook-docs -- check` | Run the build, link check, and lint directly. |
| `nix shell nixpkgs#mdbook nixpkgs#jq --command mdbook serve docs --open` | Preview the book locally. |
