# Opt into a manual

Take a manual when your project's users need one. No template seeds a book.

## Seed the book

1. Run `playbook-docs init` once from the project root.
2. Add the printed `document` and `review` instructions to `.no-mistakes.yaml`.
3. Add the printed `docs` flake check to the flake.

The `docs/` book appears and stages for commit. `nix flake check` then fails on a dead link. A non-empty `docs/` stays untouched.

## Write the pages

1. Run `nix run --inputs-from . playbook#playbook-docs -- rules` from the project root.
2. Apply the locked standard it prints first.
3. Apply your project instructions from `docs/AGENTS.md` next.
4. Keep only audience, terms, page ownership, and exceptions in `docs/AGENTS.md`.

Only the No Mistakes `document` step writes `docs/src/`. Other agents read the pages for expected behavior.

## Publish the book

1. Run `project docs-workflow <full-dev-templates-commit-SHA>`.
2. Save the output as `.github/workflows/docs.yml`.
3. Turn on GitHub Pages with "GitHub Actions" as the source.

Pull requests then build the book. The `main` branch publishes it.

## Changing it

| To change | File |
| --- | --- |
| Shared writing standard | [starter/docs-writing.md](../../starter/docs-writing.md) |
| Project instructions | [docs/AGENTS.md](../AGENTS.md) |
| Seed and check commands | [scripts/docs.sh](../../scripts/docs.sh) |
