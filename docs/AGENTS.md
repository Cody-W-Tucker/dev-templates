# Dev templates and the playbook

## What each page owes the reader

- `start-template.md`: What do I get with my choice of template? Which tools and checks do I see in the new project?
- `adopt-playbook.md`: What changes in an existing project? Which findings need a decision, and which offers can I decline?
- `ship-changes.md`: When does review pause for my answer? Why is a green pull request still open, and what does my approval cover?
- `add-manual.md`: When does my request become a page? What can I read before the merge, and when does the published book change?

The No Mistakes Document agent must rewrite any of these pages that still teach the operator's steps, even if the commands are accurate.
The numbered walkthroughs for copying files, importing modules, shipping changes and publishing the book belong in skills.
Keep the README, introduction and summary aligned with the reader's questions. Leave the procedures to the relevant skills.

## Local validation

Run `nix run .#playbook-docs -- check` here. The `Playbook manual` workflow publishes from `main`.
