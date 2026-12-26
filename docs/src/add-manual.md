# Opt into a manual

A manual gives your project a shareable human-experience book published on GitHub Pages. No template seeds one automatically, so projects opt in when they want it.

## How a change reaches the book

During shipping, the No Mistakes `document` step updates `docs/src/` whenever what a human sees, chooses or expects changed, or when you ask for a manual update directly. Other agents read the book for expected behavior and leave edits to that step unless you ask them to edit pages directly.

Pages describe what a person experiences, never how the code works. Procedures, CLI flags and disaster-recovery runbooks stay in skills. Every feature page ends with `## How it's built`, linking a handful of top-level repository files so an agent pointed at the page can inspect or recreate the system from source.

Seeding a manual never overwrites an existing `docs/` directory.

## What checks run before merge

A full pipeline run runs `playbook-docs check` in lint, right after the `document` step commits. The check builds the book and verifies every page and repository link. It also enforces the human-experience rules: only Mermaid code blocks, no numbered procedures or operator commands, compact `## How it's built` links, and concise prose and `README.md`.

You read changed Markdown directly in the pull request; no temporary preview site deploys before merge.

## When the published book changes

Pushing to `main` builds and publishes the updated book to GitHub Pages.

## How it's built

- [Shared writing standard](../../starter/docs-writing.md)
- [Manual CLI & linter](../../tools/playbook-docs/)
- [Pipeline instructions](../../starter/no-mistakes-docs.yaml)
- [Published docs workflow](../../starter/github/docs-workflow.yml)
