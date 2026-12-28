# Playbook manual writing rules

The manual is a **map of the system as it is now**, for the person who owns and uses it.
It exists because systems grow past what one person can hold in their head.
A page lets the reader see what is connected to what, notice what is missing, and decide what to build, change or drop next.

The No Mistakes `document` step writes `docs/src/`, including the first page and `SUMMARY.md`.
Other agents read the book to learn how the system fits together, and pass a docs request to `project ship` rather than editing pages.
When the person explicitly tells you to edit the manual yourself, edit it by these rules and ship it the same way.
Use `docs/AGENTS.md` for audience, local terms, the page list and where to verify claims. It cannot exempt a page from these rules.

## Before editing any page

Find the page that owns each changed file: the page whose "Lives in" column links it.
Edit when the change adds, removes or renames a part, changes what flows between parts, changes who can reach or depends on something, changes a choice the person has, or opens or closes a gap.
Otherwise make no edit, except to fix a broken link or a claim that is now false.

Read the code before you draw. Then update the map, the parts table, the sections and the gaps together, so they never disagree.
Rewrite the part that changed; do not append a paragraph for each pull request.
When something is removed or renamed, search all of `docs/src/` for it.

## Pages

A page covers one purpose, named for what the person does there (Read, Speak, Watch) or for what keeps the rest going (Backups).
Never name a page for a technology, a module or a kind of software.

- When one tool serves two purposes and the halves work separately, split it between their pages. Your dictation and an agent's voice are two things, although both are speech.
- When it is one shared thing, one page owns it and other maps show it as a box that names the owning page.
- `index.md` says why the project exists, maps how the purposes relate, and lists the pages.
- Keep `README.md` at 40 lines or fewer, as a short entry point to the book.

## Page shape

Every page except `index.md` has this shape:

| Section | Content |
| --- | --- |
| _(intro)_ | One or two sentences on how this is set up, and the judgment that ties it together |
| _(map)_ | One Mermaid flowchart of the parts and what passes between them |
| _(parts table)_ | One row for each part: **Part**, **How it's set up now**, **Lives in** |
| `## <Part>` | One section for each part that needs more than its table row |
| `## Gaps` | Only when the map shows a gap |

### The map

- Show what goes in, what comes out and who acts on it. Start with the person when they start it.
- Put a verb phrase on every arrow that says what actually happens: "twice a day, marks read what is unlike your bookmarks", not "integrates with".
- Use the names a person would say. Keep to about 15 boxes; join boxes that behave the same.
- Read each arrow back against the code. Never write "all", "every" or "any" until you have checked each member. When something reaches only some of a group, say which.

### The parts table

**Lives in** links the file or directory that sets the part up. These links decide which page owns a file, and lead an agent to the source.
Link the narrowest path that holds the part, three at most, and never a helper script.

### The part sections

Open with one sentence on what the part changes for the person. Then use the lines that apply, in this order:

- **What goes in:** its sources, and how fresh they are.
- **What comes out:** what it produces or does.
- **Who uses it:** the people, agents and other parts that reach it, and any that do not.
- **What it relies on:** what makes it stop working.
- **What you can change:** the choices that are open, and where they were last set.

For example:

> ## Past sessions
>
> You can stop in one harness and carry on in another, because each can look up what the others did.
>
> - **What goes in:** sessions from all five harnesses. The desktop's sessions reach the server overnight, so today's work is not searchable there until tomorrow.
> - **What comes out:** matching pieces of old sessions, found by wording and by meaning.
> - **Who uses it:** all five harnesses, and the assistant, which can only search.
> - **What it relies on:** the embedding model on the server, for search by meaning.
> - **What you can change:** whether results arrive without asking, and which harnesses are left out.

A section over about 110 words has become a recap of the configuration; cut it.
When a part needs more because it holds several parts, it is a purpose of its own: give it a page.
Skip the section when the table row already says it.

### Gaps

A gap is a connection or an ability that a reader would expect from the rest of the map and that does not exist.
Draw it as a red box between the parts it would join, with dotted lines:

- Give the box the class `gap` and a label that starts with `GAP:`, as in `g1["GAP: feeds are not searchable"]:::gap`.
- Define the class in the same diagram: `classDef gap stroke:#d33,stroke-width:3px,color:#d33`.
- Join it with `-.-`.

Then give each one a row under `## Gaps`: **Gap**, **What it costs you**, **A way to close it**.
Prefer a way that uses a part the system already has, and check that the part can do it. The row offers an option; it is not a plan.

- A separation someone chose is not a gap. State it under **Who uses it**.
- When neither the code nor its history shows whether it was chosen, do not draw it. Raise it as a question for the person.
- When a change closes a gap, remove its box and its row, and draw the real arrow.
- Never keep a gap you have not checked against the current code.

## What each sentence must do

1. **Say something true only of this system.** Delete what the reader already knows, such as what a coding agent or a feed reader is.
2. **State what is, not what to do.** Procedures, setup, troubleshooting and recovery live in skills.
3. **Carry judgment.** Say what a set of settings amounts to, what one thing depends on, or where two things differ. Do not restate the code's values or descriptions one by one.

Say each thing once and link to it from elsewhere. Say when a surprise, such as a delay or a refusal, is intended.
Never invent behavior or numbers. When you give a measured number, give its date.
Leave out flags, schemas, ports and model versions unless the person chooses between them.
A manual may be public: leave out security internals, private names and account details.

| Recap (wrong) | Map (right) |
| --- | --- |
| "Shared MCP servers are declared in `mcp.nix`." | "One list of tools feeds all five harnesses, so a tool added once appears in each." |
| "Langfuse provides tracing for coding agents." | "Claude Code, OpenCode and Pi are traced. Codex and Antigravity are not, so their work is missing from every score." |
| "The curator uses embeddings to rank feed entries." | "What you bookmark decides which feed entries stay unread." |

## Style and enforced lint

- One term for one thing. Active voice, present tense. State the condition before its effect.
- Aim for 25 words or fewer in a sentence. No filler and no marketing words.

`playbook-docs check` enforces these rules in `lint`:

- Every `.md` file in `docs/src/` is listed in `SUMMARY.md`, and every link resolves.
- Every page except `index.md` has a Mermaid map and links at least one repository file under "Lives in".
- A map with a `GAP:` box styles it with the `gap` class, and the page has `## Gaps`. A page with `## Gaps` has a `GAP:` box.
- Every file that `docs/coverage.toml` covers is linked by a page under "Lives in", directly or through its directory.
- No prose sentence over 35 words; no bullet item or table cell over 65 words.
- No fenced code blocks except closed `mermaid` diagrams.
- No numbered step lists and no operator commands (`systemctl`, `journalctl`, `sops edit`, `git revert`, `curl http`).
- `README.md` is 40 lines or fewer.

The check cannot tell whether a map is true. That is the writer's job, and then the reviewer's.

## Mechanics

- **Add a page:** create `docs/src/<name>.md` (kebab-case), list it in `docs/src/SUMMARY.md`, and `git add` it.
- **Link to a page:** `[Title](page.md)`, with a heading anchor if needed.
- **Link to a repository file:** a path relative to `docs/src/`, such as `../../flake.nix`. The build rewrites it to a link on the repository's host and fails if the file does not exist.
- **Cover source files:** `docs/coverage.toml` lists `covers` globs and an `except` list for plumbing that belongs to no purpose. Without the file, nothing is required.
- **Check:** `playbook-docs check` builds the book, verifies links and enforces the lint rules.
- **Preview:** `nix shell nixpkgs#mdbook nixpkgs#jq --command mdbook serve docs --open`.
