# Playbook manual writing rules

Only the No Mistakes `document` step writes `docs/src/`, including the first page and `SUMMARY.md`.
Other agents read the book to learn what users expect. Even for a docs-only request, pass the request and expected behavior to `project ship` rather than editing pages.

The book is built with mdBook from `docs/src/`.
It is the manual for the people who use what this project makes, written from what they asked for, not from the code.
The request behind a change says what they will see and do; the diff only confirms names, keys, commands and addresses.
Never invent behavior or numbers. Use `docs/AGENTS.md` for local terms, page ownership and explicit project exceptions.

## What a page records

A page records the project as its user meets it: what to press, open or run, and what then happens.
The code, the project's memory and its history hold everything below that: the implementation, decisions and their reasons, benchmarks.

Apply two tests to each sentence:

1. **Is it specific to this project?** Delete general knowledge a capable reader or a model already has.
2. **Does the user experience it?** Delete what only the code experiences: option values, port lists, configuration tables, reasons for a choice. The _Changing it_ table links the files for that.

Keep commands that exist only here, addresses, custom keys, flows that cross machines or services, and results that look like a fault but are intended.

Give one-time cleanup and migration steps directly to the user in conversation. Keep them out of the manual.
Group pages by feature. Name a machine or environment only where the user encounters a difference.

Keep pages atomic: one feature per page, named for what it does for the user.
Do not restate a script's steps; give the command and its visible result.
Show a shared component on the page of each feature that uses it, not on a page of its own.

Say each thing once.
Commands live on one page, and other pages link there.
Define a term on the page that uses it; there is no glossary.

Keep operator guidance in this book and instructions for agents in the nearest `AGENTS.md`.
Reserve local READMEs for temporary workarounds with a removal condition.
When agreed behavior changes, update the page in the same change.
A number enters a page only when it is part of what the user expects.

## Page shape

Use this structure for every feature page. End with a **Changing it** table linking each change to its repository file.

| Section | Content |
| --- | --- |
| _(intro)_ | One or two sentences: what the user gets |
| Task sections | Actions and their results: keys, commands, URLs, and what then appears |
| Changing it | "To change" → file |

State normal behavior as the result of an action, not as a separate list.
A result the user could mistake for a fault, such as a delay or a missing item, belongs in the description of the action that causes it.
Add a small diagram only for a flow the user experiences across components or machines.

## Style

ASD-STE100 writing rules for a technical reader:

- One term for one thing.
- Procedures: 20 words or fewer per sentence, one instruction per step, imperative. Descriptions: 25 words or fewer.
- Active voice, present tense. Condition before instruction.
- Tables for lookups, numbered lists for sequences.
- No filler and no marketing words.

Before handing back a page, check each sentence against both tests and the word limits.
Check that each sequence is numbered, each step has one instruction, and the page shows the observable result.

## Mechanics

- **Add a page:** create `docs/src/<name>.md` (kebab-case), list it in `docs/src/SUMMARY.md`, and `git add` it. An unlisted page is not published, and a listed page without a file fails the build.
- **Link to a page:** `[Title](page.md)`, with a heading anchor if needed.
- **Link to a repository file:** a path relative to `docs/src/`, such as `../../flake.nix`. The build rewrites it to a link on the repository's host and fails if the file does not exist.
- **Diagrams:** ` ```mermaid ` blocks.
- **Check:** `playbook-docs check` builds the book and fails on a dead link.
- **Preview:** `nix shell nixpkgs#mdbook nixpkgs#jq --command mdbook serve docs --open`.
