# Opt into a manual

Docs stay opt-in. Take them when your project's users need a manual; no template seeds a book.

## Seed the book

Run `playbook-docs init` once from your project. It seeds `docs/` with an mdBook book and the rules for writing it, plus a link checker that fails the build on a dead link. It prints the No Mistakes `document` instructions and the flake check to add.

Add the printed `document` and `review` instructions to `.no-mistakes.yaml`. Add the printed `docs` flake check, so `nix flake check` fails on a dead link.

## Publish the book

Run `project docs-workflow <full-dev-templates-commit-SHA>` and save the output as `.github/workflows/docs.yml`. Turn on GitHub Pages with "GitHub Actions" as the source. Pull requests then build the book, and `main` publishes it.

A project that already has a book keeps it: `init` refuses to write into a non-empty `docs/`. Copy the parts it wants from the playbook's starter files by hand.
