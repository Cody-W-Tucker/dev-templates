# Playbook manual writing rules

The No Mistakes `document` step writes `docs/src/`, including the first page and `SUMMARY.md`.
Other agents read the book to learn what users expect, and pass a docs request and its expected behavior to `project ship` rather than editing pages.
When the person explicitly tells you to edit the manual yourself, edit it by these rules and ship it the same way.

The book is built with mdBook from `docs/src/`.
It is the **human experience manual** for the people who use what this project makes, written from what they experience, not from the code.
Every page must stand on its own as a link you can share with a smart peer to show how this works.
A human reads it to understand the experience; an agent pointed at the page follows `## How it's built` to the live code and skills to inspect or recreate it.

Never invent behavior or numbers.
Use `docs/AGENTS.md` only for audience, local terms, page ownership and where to verify claims.
Never use `docs/AGENTS.md` to exempt pages from this standard or turn the manual into a CLI, schema or contributor reference.

## Before editing any page

State in one sentence what a person now sees, chooses or notices differently.
If nothing changed for the human — only code, flags, schemas, internal scripts, CSS polish, model pins or agent instructions — make no manual edits, except fixing a broken link or deleting a now-false claim.

Do not bolt a new paragraph onto the end of a page for every pull request.
Compress, rewrite or split the page around its reader question instead.
When behavior is removed or renamed, search all of `docs/src/` for stale mentions.

## Book structure

- **`index.md`:** Open with the project's strategy-oriented purpose, show **The loop** in a small Mermaid diagram of how it works in practice, and summarize **How it works** in a concise principles table.
- **Primary workflow page** (such as `getting-started.md`): Explain working with the project day to day, the handful of commands a person actually types, and what runs automatically — kept conceptual, never enumerating internal plumbing.
- **Feature pages:** Group by what the person is doing or experiencing, never by internal module, service, technology or flake output.

## What a feature page records

A page answers “What should I expect?” A skill answers “How do I do it?”
All procedures — including setup, configuration, troubleshooting and disaster recovery — live in skills, never in the manual.
The code, `--help`, `docs/decisions.md` and session memory hold everything below the human experience: flags, JSON schemas, options, ports, model IDs and architectural rationale.

Apply two tests to each sentence:

1. **Would a peer need this to understand the experience?** Delete general knowledge, internal plumbing, config keys, CSS dimensions, model names and migration history.
2. **Does the human in the chair experience it?** Delete what only the code or an agent experiences. Point to the top-level files in `## How it's built` instead.

Mention a command, address or key only when the person encounters it directly and needs it to recognize the experience.
Describe flows across machines or services and results that look like a fault but are intended.

Keep pages atomic: one human experience per page, named for what it does for the person.
Show a shared component on the page of each experience that uses it, not on a page of its own.
Say each thing once; link to its owning page from elsewhere.
Define a term on the page that uses it; there is no glossary.
Keep `README.md` at 40 lines or fewer as a short entry point to the book.

## Page shape

Use this structure for every feature page (every page except `index.md`):

| Section | Content |
| --- | --- |
| _(intro)_ | One or two sentences: when you reach for this and what you get |
| Experience sections | What you do or ask for, what you see, choices you face and intended surprises |
| `## How it's built` | 1 to 6 top-level repository file or directory links (no duplicates) |

State normal behavior as the result of an action, not as a separate list.
Place an intended surprise — such as a delay, refusal or wait — in the description of the action that causes it.
Add a small Mermaid diagram only for a flow the person experiences across tools or machines.
Link only top-level entry points in `## How it's built` (never internal helper scripts) so an agent pointed at the page can follow the rest from source.

## Examples: code recap vs. human experience

- **Code recap (wrong):** “Hindsight reranks with `bge-reranker-v2-m3`. A very long memory fails to rerank instead of truncating.”
  **Human experience (right):** *No manual edit.* Internal model swap; nothing changed for the person.
- **Code recap (wrong):** “`ca-research calibrate` reads `{name, kind, cases}` JSON on stdin and checks `min_macro_f1`, Rogan-Gladen prevalence and Youden's J.”
  **Human experience (right):** “Before trusting an automated judge, calibrate it against your own labels. It reports whether the judge is reliable enough to use or marks it uncalibrated.”
- **Code recap (wrong):** “`astro-init` keeps `.gitignore` entries, appends Astro's `AGENTS.md`, and ignores `.agents/` and `.claude/` in Prettier.”
  **Human experience (right):** “Initializing an Astro project keeps your existing setup and stops without overwriting conflicting files.”

## Style and enforced lint

ASD-STE100 writing rules for a technical reader:

- One term for one thing.
- Active voice, present tense. State the condition before its effect.
- Descriptions: target 25 words or fewer per sentence.
- Use short tables for lookups. Describe events in the order the person experiences them.
- No filler and no marketing words.

`playbook-docs check` enforces these hard rules in `lint`:

- Every `.md` file in `docs/src/` is listed in `SUMMARY.md`, and every link resolves.
- No prose sentence over 35 words; no bullet item or table cell over 65 words.
- No fenced code blocks except `mermaid` diagrams.
- No numbered step lists and no operator commands (`systemctl`, `journalctl`, `sops edit`, `git revert`, `curl http`).
- Every feature page ends with `## How it's built` containing 1 to 6 unique repository links.
- `README.md` is 40 lines or fewer.

## Mechanics

- **Add a page:** create `docs/src/<name>.md` (kebab-case), list it in `docs/src/SUMMARY.md`, and `git add` it.
- **Link to a page:** `[Title](page.md)`, with a heading anchor if needed.
- **Link to a repository file:** a path relative to `docs/src/`, such as `../../flake.nix`. The build rewrites it to a link on the repository's host and fails if the file does not exist.
- **Diagrams:** ` ```mermaid ` blocks.
- **Check:** `playbook-docs check` builds the book, verifies links and enforces the manual lint rules.
- **Preview:** `nix shell nixpkgs#mdbook nixpkgs#jq --command mdbook serve docs --open`.
