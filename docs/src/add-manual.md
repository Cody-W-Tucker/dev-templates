# Opt into a manual

A manual maps how a project's system fits together for the person who owns it, and publishes through the project's default branch. No template seeds one, so a project opts in once when it wants that map.

```mermaid
flowchart LR
  you(["You"]) -->|"run playbook-docs init"| seed["Seeded docs tree<br/>book, first page, local notes"]
  seed -->|"copies the standard and starter page into"| pages["docs/src pages<br/>map, parts table, gaps"]
  rules["playbook-docs rules<br/>shared standard plus local notes"] -->|"guides the document step and reviewers"| doc["Document step and reviewer<br/>read changed code"]
  doc -->|"updates owning page and SUMMARY"| pages
  coverage["docs/coverage.toml<br/>optional covers and except globs"] -->|"requires every covered file be linked from a page's Lives in column"| check["playbook-docs check<br/>mdbook build plus lint"]
  pages -->|"checked by"| check
  pipeline["No Mistakes pipeline<br/>lint after document commits"] -->|"runs"| check
  check -->|"fails the merge when links or rules break"| pipeline
  pages -->|"push to default branch"| publish["Docs workflow<br/>build and GitHub Pages"]
  publish -->|"serves the book to"| reader["Reader and agents"]
```

| Part | How it's set up now | Lives in |
| --- | --- | --- |
| Manual CLI and linter | `init` seeds a new book once, `rules` prints the locked standard with local notes, and `check` builds and lints the pages. | [Manual tool](../../tools/playbook-docs/) |
| Writing standard | Defines system-map pages: intro, Mermaid map, parts table with Lives in, short part sections, red GAP boxes and a Gaps table. | [Writing standard](../../starter/docs-writing.md) |
| Seed and pipeline instructions | Init copies docs scaffolding and prints document and review instructions for a project's pipeline. | [Starter docs](../../starter/docs/) · [Pipeline instructions](../../starter/no-mistakes-docs.yaml) |
| Coverage config | Optional `docs/coverage.toml` lists `covers` globs and `except` plumbing; when present, check requires each covered file to be linked under "Lives in" by a page, directly or through its directory. | [Manual tool](../../tools/playbook-docs/) |
| Publishing workflow | Reusable workflow builds with mdBook from the locked nixpkgs revision and publishes on the default branch; callers pin a commit SHA. It never evaluates the project's flake, so it does not run `playbook-docs check`; the pipeline does. | [Docs workflow](../../.github/workflows/docs.yml) · [Publish caller](../../.github/workflows/publish-docs.yml) · [Starter caller](../../starter/github/docs-workflow.yml) |

## The page standard

A page maps one purpose as it is now, so a reader sees connections and missing pieces instead of a feature tour.

- **What goes in:** changed code, page list and local terms, standard from `playbook-docs rules`.
- **What comes out:** intro, Mermaid map, parts table with **Lives in** links, short sections, a **Gaps** table for a red `GAP:` box; `## How it's built` links move to the table.
- **Who uses it:** `document` writes from code; agents read; review checks arrows and gaps.
- **What it relies on:** `book.toml`, mdBook, `SUMMARY.md`, a Lives in repo link on every page except `index.md`.
- **What you can change:** grouping, local terms, optional `docs/coverage.toml`; a deliberate gap is a question.

## When the book checks and publishes

Lint and publication are separate paths: lint runs in the pipeline, and only a push to the default branch publishes.

- **What goes in:** `docs/src/`, `SUMMARY.md`, optional `docs/coverage.toml`, a flake check running `playbook-docs check`.
- **What comes out:** lint fails on orphans, dead links, missing maps, unstyled or unpaired `GAP:` boxes, pages with no Lives in repo link, uncovered files, long prose, banned or unclosed code fences, steps or operator commands; the workflow builds with mdBook and deploys Pages from the default branch.
- **Who uses it:** pipeline lint after `document`; reviewers; readers.
- **What it relies on:** locked mdBook; project owns notes and files; init never overwrites existing `docs/`.
- **What you can change:** edit pages on request; preview with mdBook.
