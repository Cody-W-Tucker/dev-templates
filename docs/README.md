# docs

This directory is the playbook's human-experience manual. It builds with mdBook from `docs/src/` and publishes to GitHub Pages on every push to `main`.

## Layout

| Path | Holds |
| --- | --- |
| `book.toml` | mdBook settings, source links, Mermaid support, and edit links. |
| `src/` | Manual pages and `SUMMARY.md`. The No Mistakes `document` step owns this directory. |
| `AGENTS.md` | Project-specific instructions for anyone writing in `docs/src/`. |
| `source-links.sh`, `diagrams.css`, `mermaid-init.js` | Symlinks to `starter/docs/`, shared with project manuals. |

The manual describes what a person using the playbook experiences. Each feature page ends with `## How it's built` links to the top-level source files. Read the published book at <https://cody-w-tucker.github.io/dev-templates/>.

The No Mistakes `document` step updates `docs/src/` from the user experience in the change. Agents read the book for expected behavior and leave page edits to that step unless the person asks them to edit a page.

## Commands

| Command | Purpose |
| --- | --- |
| `nix build --no-link .#checks.x86_64-linux.docs` | Build the manual and run `playbook-docs check`. |
| `nix run .#playbook-docs -- check` | Run the build, link check, and lint directly. |
| `nix shell nixpkgs#mdbook nixpkgs#jq --command mdbook serve docs --open` | Preview the book locally. |
