# Opt into a manual

A manual gives your project's users a published book. No template seeds one.

## When your request becomes a page

Your request becomes a page in the `document` step. Only that step writes `docs/src/`. Other agents read the pages for expected behavior.

You describe what your users will see and do. The page records that experience. Procedures stay in skills, not in the book.

A `docs/` directory that already holds pages stays untouched by seeding.

## What you can read before the merge

Each pull request builds the book. You read the built pages from that run. A dead link fails the check before it merges.

The writing standard lives in the locked playbook. Your project instructions live in `docs/AGENTS.md`.

## When the published book changes

The `main` branch publishes the book. Merged pages appear there. GitHub Pages serves the new pages after the publish run.

## Changing it

| To change | File |
| --- | --- |
| Shared writing standard | [starter/docs-writing.md](../../starter/docs-writing.md) |
| Project instructions | [docs/AGENTS.md](../AGENTS.md) |
| Seed and check commands | [scripts/docs.sh](../../scripts/docs.sh) |
